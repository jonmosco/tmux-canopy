#!/usr/bin/env python3
"""Record the README demo and focused feature walkthrough from real tmux clients.

The preview starts at a blank shell and visibly builds its workspace. Both
recordings use private tmux servers, fictional projects, and real scripted
agent hook events, then render asciinema captures with agg. No user's sessions,
config, or projects are captured.

    python3 docs/demo/record.py --output /tmp/canopy-demo-review
    python3 docs/demo/record.py --demo preview  # only the README demo

Requires tmux, fzf, git, Python 3, asciinema 3, agg, and on macOS coreutils
(gsleep). ffmpeg exports the preview still. Review the GIFs at README size and
check the .cast files for private data before copying assets into docs/assets.
The .cast files are ignored by git and can be played with `asciinema play`.
"""
import argparse
import fcntl
import json
import os
from pathlib import Path
import pty
import shlex
import shutil
import struct
import subprocess as sp
import sys
import tempfile
import termios
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
SOCKET = f'canopy-demo-{os.getpid()}'
STAGE_SOCKET = f'{SOCKET}-stage'
COLS, ROWS = 120, 32
# The preview keeps the dock at one quarter of a 100-column terminal, and
# starts at the first interaction so the whole tmux workflow fits in one loop.
PREVIEW_COLS = 100
PREVIEW_WIDTH = 25


def drain_pty(master):
    """Read and discard what the recorded terminal prints so the pty never fills."""
    while True:
        try:
            if not os.read(master, 65536):
                return
        except OSError:
            return


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', default=str(ROOT / 'docs' / 'assets'), help='directory for the .cast and .gif')
    parser.add_argument('--font-family', default='Hack Nerd Font Mono,JetBrains Mono,Menlo')
    parser.add_argument('--theme', default='dracula')
    parser.add_argument('--poster', type=float, default=None, help='preview GIF time in seconds for the still')
    parser.add_argument('--demo', choices=('both', 'preview', 'walkthrough', 'tour'), default='both')
    parser.add_argument('--hero', action='store_true', help='frame the tmux workflow for the README (requires Pillow)')
    parser.add_argument('--speed', type=float, default=None, help='GIF playback speed (the tour defaults to 1.25)')
    parser.add_argument('--smoke', action='store_true', help='run attached PTY actions and assertions without agg')
    args = parser.parse_args()
    if args.hero:
        args.demo = 'preview'
        args.theme = 'kanagawa'
    if args.demo == 'both':
        extra = ['--smoke'] if args.smoke else []
        poster_args = [] if args.poster is None else ['--poster', str(args.poster)]
        for demo in ('preview', 'walkthrough'):
            sp.run([sys.executable, __file__, '--demo', demo, '--output', args.output,
                    '--font-family', args.font_family, '--theme', args.theme,
                    *poster_args, *extra], check=True)
        return
    # GitHub shows the GIF about 830 px wide, which makes column count and font size
    # two separate levers. Columns decide how large the text looks on the page: fewer
    # columns, bigger glyphs. Font size decides the resolution agg renders at, so a
    # larger one is downsampled into the same 830 px and arrives antialiased rather
    # than soft; see the agg call at the end, where the tour asks for more.
    #
    # The preview and tour use 100 columns so captions fit beside the window tabs.
    cols = PREVIEW_COLS if args.demo in ('preview', 'tour') else COLS
    required = ('tmux', 'fzf', 'git', 'asciinema') if args.smoke else ('tmux', 'fzf', 'git', 'asciinema', 'agg')
    for tool in required:
        if not shutil.which(tool):
            sys.exit(f'{tool} is required')
    sleeper = shutil.which('gsleep' if sys.platform == 'darwin' else 'sleep')
    if not sleeper:
        sys.exit('gsleep is required on macOS (brew install coreutils)')
    editor_bin = shutil.which('nvim') or shutil.which('vim')
    if not editor_bin:
        sys.exit('nvim or vim is required for the editor scene')
    real_home = str(Path.home().resolve())
    output = Path('/tmp/canopy-demo-smoke' if args.smoke else args.output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    name = {'preview': 'canopy-demo', 'walkthrough': 'canopy-walkthrough', 'tour': 'canopy-tour'}[args.demo]
    still_name = name
    cast, gif = output / f'{name}.cast', output / f'{name}.gif'

    with tempfile.TemporaryDirectory(prefix='canopy-demo-') as directory:
        if args.hero:
            cast, gif = Path(directory) / 'hero.cast', Path(directory) / 'hero.gif'
        home = Path(directory).resolve() / 'home'
        bin_dir = Path(directory) / 'bin'
        path_bin = Path(directory) / 'bin-path'
        for path in (home / 'acme-api' / 'src' / 'auth',
                     home / 'acme-api' / 'tests' / 'integration',
                     home / 'acme-api' / 'config',
                     home / 'acme-web' / 'src' / 'pages',
                     home / 'acme-web' / 'src' / 'components',
                     home / 'acme-web' / 'tests',
                     home / 'projects' / 'web' / 'src' / 'pages',
                     home / 'projects' / 'web' / 'src' / 'session',
                     home / 'projects' / 'payments' / 'src',
                     home / 'projects' / 'payments' / 'tests',
                     home / 'notes', bin_dir, path_bin):
            path.mkdir(parents=True)
        login_ts = (
            'import { checkRateLimit } from "./limiter";\n'
            'import { issueToken, verifyPassword } from "./tokens";\n\n'
            'export interface LoginRequest {\n'
            '  email: string;\n'
            '  password: string;\n'
            '  ipAddress: string;\n'
            '}\n\n'
            'export async function login(req: LoginRequest) {\n'
            '  const allowed = await checkRateLimit(req.ipAddress, {\n'
            '    windowSeconds: 60,\n'
            '    maxAttempts: 5,\n'
            '  });\n'
            '  if (!allowed) {\n'
            '    return { status: 429, error: "Too many login attempts" };\n'
            '  }\n\n'
            '  const user = await verifyPassword(req.email, req.password);\n'
            '  if (!user) {\n'
            '    return { status: 401, error: "Invalid credentials" };\n'
            '  }\n\n'
            '  return { status: 200, token: await issueToken(user.id) };\n'
            '}\n'
        )
        fixtures = {
            home / 'acme-api' / 'src' / 'auth' / 'login.ts': login_ts,
            home / 'acme-api' / 'tests' / 'integration' / 'login.test.ts': 'describe("login", () => {});\n',
            home / 'acme-api' / 'tests' / 'integration' / 'session.test.ts': 'describe("session", () => {});\n',
            home / 'acme-api' / 'config' / 'routes.yml': 'health: /health\n',
            home / 'acme-web' / 'src' / 'pages' / 'settings.tsx': 'export function Settings() {}\n',
            home / 'acme-web' / 'src' / 'components' / 'Profile.tsx': 'export function Profile() {}\n',
            home / 'acme-web' / 'tests' / 'settings.test.tsx': 'describe("settings", () => {});\n',
            home / 'projects' / 'web' / 'src' / 'pages' / 'settings.tsx': 'export function Settings() {\n  return <main>Account settings</main>;\n}\n',
            home / 'projects' / 'web' / 'src' / 'session' / 'store.ts': 'export class SessionStore {\n  ttl = 900;\n  backend = "memory";\n}\n',
            home / 'projects' / 'payments' / 'src' / 'webhooks.py': 'def handle_stripe_event(payload):\n    return {"ok": True}\n',
            home / 'projects' / 'payments' / 'tests' / 'webhooks.py': 'def test_retry_backoff():\n    assert True\n',
        }
        for path, content in fixtures.items():
            path.write_text(content)
        repos = ((home / 'acme-api', 'main'),
                 (home / 'acme-web', 'feature/settings'),
                 (home / 'projects' / 'web', 'redis'),
                 (home / 'projects' / 'payments', 'retry'))
        for project, branch in repos:
            sp.run(['git', '-C', str(project), 'init', '-q', '-b', branch], check=True)
            sp.run(['git', '-C', str(project), '-c', 'user.name=Canopy Demo',
                    '-c', 'user.email=demo@example.com', 'add', '.'], check=True)
            sp.run(['git', '-C', str(project), '-c', 'user.name=Canopy Demo',
                    '-c', 'user.email=demo@example.com', 'commit', '-q', '-m', 'demo fixture'], check=True)
        if args.demo in ('preview', 'tour'):
            (home / 'projects' / 'web' / 'src' / 'session' / 'store.ts').write_text(
                'export interface CacheOptions {\n  url?: string;\n  ttlSeconds: number;\n  prefix: string;\n}\n\n'
                'export class SessionStore {\n  ttlSeconds = 3600;\n  prefix = "sess:";\n'
                '  async get(id: string) {\n    return `${this.prefix}${id}`;\n  }\n}\n')
            (home / 'projects' / 'web' / 'src' / 'pages' / 'settings.tsx').write_text(
                'import { SessionStore } from "../session/store";\n\n'
                'export function Settings() {\n  const store = new SessionStore();\n'
                '  return <main data-ttl={store.ttlSeconds}>Account settings</main>;\n}\n')
        env = {'PATH': f'{path_bin}:{os.environ["PATH"]}', 'HOME': str(home), 'TERM': 'xterm-256color',
               'LANG': os.environ.get('LANG', 'en_US.UTF-8'), 'SHELL': '/bin/bash',
               'BASH_SILENCE_DEPRECATION_WARNING': '1'}

        def run_tm(socket, *argv):
            # Keep the tmux server in the fictional project so unqualified
            # splits and new windows inherit it rather than the checkout.
            result = sp.run(['tmux', '-L', socket, *argv], env=env, cwd=str(home / 'acme-api'),
                            capture_output=True, text=True, timeout=15)
            if result.returncode:
                raise RuntimeError((argv, result.stderr))
            return result.stdout.strip()

        def tm(*argv):
            return run_tm(SOCKET, *argv)

        def stage(*argv):
            return run_tm(STAGE_SOCKET, *argv)

        # Agents are detected by process name, so each fake agent is a renamed
        # sleep binary. A wrapper prints a fictional transcript, then execs it.
        for name in ('claude', 'codex', 'opencode', 'api-server'):
            shutil.copy(sleeper, bin_dir / name)

        def program(name, text, then):
            script = bin_dir / f'{name}.sh'
            # Agents draw their own UI; hide the terminal cursor for them.
            cursor = "printf '\\033[?25l'\n" if then.startswith(f'exec {bin_dir}') else ''
            script.write_text('#!/bin/bash\nprintf \'\\033[2J\\033[H\'\ncat <<\'DEMO\'\n' + text + '\nDEMO\n' + cursor + then + '\n')
            script.chmod(0o755)
            return str(script)

        editor_script = bin_dir / 'editor.sh'
        editor_script.write_text(
            '#!/bin/bash\n'
            f'exec "{editor_bin}" --clean -n "+syntax on" '
            '"+set number signcolumn=no laststatus=2 noshowmode cursorline nowrap background=dark" '
            '"+call cursor(10, 17)" src/auth/login.ts\n'
        )
        editor_script.chmod(0o755)

        shell = 'export PS1="\\[\\033[32m\\]\\w\\[\\033[0m\\] $ "; exec bash --noprofile --norc -i'
        api_agent = program('api-agent', '''
 \033[38;5;173m✻\033[0m Claude Code \033[2m(demo)\033[0m

 \033[1m>\033[0m add rate limiting to the login endpoint

 \033[38;5;173m⏺\033[0m Reading src/auth/login.ts
 \033[38;5;173m⏺\033[0m Planning the change with two subagents…''', f'exec {bin_dir}/claude 3600')
        web_agent = program('web-agent', '''
 \033[38;5;173m✻\033[0m Claude Code \033[2m(demo)\033[0m

 \033[1m>\033[0m make settings responsive

 \033[38;5;173m⏺\033[0m Updating src/pages/settings.tsx
 \033[38;5;173m⏺\033[0m Running the component tests…''', f'exec {bin_dir}/claude 3600')
        if args.hero:
            api_agent = program('login', '''
  \033[38;5;173m✻\033[0m \033[1mClaude Code\033[0m   \033[2macme-api · main\033[0m

  \033[36m❯ Add rate limiting to the login endpoint.\033[0m
    Keep the existing session flow intact.

  \033[38;5;173m●\033[0m \033[1mExplore\033[0m  Trace the login flow
    \033[2m└─ Reading src/auth/login.ts\033[0m
  \033[38;5;173m●\033[0m \033[1mPlan\033[0m     Check retry behavior
    \033[2m└─ Reviewing integration tests\033[0m

  \033[32m●\033[0m Read  src/auth/limiter.ts
  \033[32m●\033[0m Edit  src/auth/login.ts  \033[32m+6\033[0m \033[31m−1\033[0m

  \033[2m  10   export async function login(req) {\033[0m
  \033[32m+ 11     const allowed = await checkRateLimit(
  + 12       req.ip, { maxAttempts: 5 }
  + 13     );
  + 14     if (!allowed) {
  + 15       return { status: 429 };
  + 16     }\033[0m

  \033[36m●\033[0m Bash  npm test -- login
    \033[2m└─ Running integration tests…\033[0m

  \033[38;5;173m✻ Working…\033[0m''', f'exec {bin_dir}/claude 3600')
        cache_agent = program('cache-agent', '''
 \033[36m▣\033[0m \033[1mOpenCode\033[0m \033[2m(demo)\033[0m

 \033[1m›\033[0m persist user sessions across web workers

 \033[36m⏺\033[0m Inspecting src/session/store.ts
 \033[36m⏺\033[0m Comparing cache backends…''', f'exec {bin_dir}/opencode 3600')
        billing_agent = program('billing-agent', '''
 \033[1mCodex\033[0m \033[2m(demo)\033[0m

 \033[1m›\033[0m add exponential retry backoff for Stripe webhooks

 \033[32m•\033[0m Updated src/webhooks.py
 \033[32m•\033[0m Prepared retry test cases in tests/webhooks.py''', f'exec {bin_dir}/codex 3600')
        codex = program('codex', '''
 \033[1mCodex\033[0m \033[2m(demo)\033[0m

 \033[1m›\033[0m write release notes for v2.4

 \033[2mwaiting for your next prompt\033[0m''', f'exec {bin_dir}/codex 3600')
        tests = program('tests', '''\033[32m~/acme-api/tests/integration\033[0m $ make test

 \033[32mPASS\033[0m  src/auth/login.test.ts
 \033[32mPASS\033[0m  src/auth/session.test.ts
 \033[32mPASS\033[0m  src/routes/health.test.ts

 Tests:  \033[32m42 passed\033[0m, 42 total''', shell)
        git = program('git', '''\033[32m~/acme-web\033[0m $ git log
\033[33m9f2c1ab\033[0m tidy settings
\033[33m41d07ce\033[0m avatar upload
\033[33m7be95a2\033[0m theme toggle
\033[33mc3aa610\033[0m bump deps''', shell)
        notes = program('notes', '''\033[32m~/notes\033[0m $ cat today.md
- review the rate limit PR
- ship v2.4 release notes''', shell)

        server = program('server', '''\033[32m~/acme-api\033[0m $ api-server --port 3000

 \033[2m[12:04:11]\033[0m listening on \033[1m:3000\033[0m
 \033[2m[12:04:19]\033[0m \033[32mGET\033[0m  /health            \033[2m200  2ms\033[0m
 \033[2m[12:04:23]\033[0m \033[32mPOST\033[0m /login             \033[2m200  48ms\033[0m''', f'exec {bin_dir}/api-server 3600')
        logs = program('logs', '''\033[32m~/projects/payments\033[0m $ tail -f stripe.log

 \033[2m12:05:02\033[0m invoice.paid        \033[32mok\033[0m
 \033[2m12:05:09\033[0m charge.refunded     \033[32mok\033[0m
 \033[2m12:05:14\033[0m invoice.failed      \033[33mretry in 30s\033[0m''', shell)
        if args.demo == 'preview':
            workflow_agent = program('workflow-agent', '''
 \033[38;5;173m✻\033[0m Claude Code \033[2m(demo)\033[0m

 \033[1m>\033[0m add rate limiting to login

 \033[38;5;173m⏺\033[0m Reading src/auth/login.ts
 \033[38;5;173m⏺\033[0m Running npm test
 \033[38;5;173m✻\033[0m Working…''', f'exec {bin_dir}/claude 3600')
            claude_cmd = path_bin / 'claude'
            claude_cmd.write_text('#!/bin/bash\nexec ' + shlex.quote(workflow_agent) + '\n')
            npm_cmd = path_bin / 'npm'
            npm_cmd.write_text('#!/bin/bash\n[[ "${1:-}" == test ]] || exit 1\nexec ' + shlex.quote(tests) + '\n')
            claude_cmd.chmod(0o755)
            npm_cmd.chmod(0o755)

        shell_rc = Path(directory) / 'demo.bashrc'
        shell_rc.write_text('PS1=\'\\[\\033[32m\\]\\w\\[\\033[0m\\] $ \'\n')

        alerts_mode = 'off' if args.demo in ('preview', 'tour') else 'tmux'
        if args.demo == 'preview':
            sidebar_width = PREVIEW_WIDTH
        elif args.demo == 'tour':
            sidebar_width = 42
        else:
            sidebar_width = 40
        agents_default = 'off' if args.demo == 'tour' else 'on'
        config = Path(directory) / 'tmux.conf'
        config.write_text(f'''
set -g default-terminal tmux-256color
set -g default-shell /bin/bash
set -g default-command 'exec /bin/bash --noprofile --rcfile "{shell_rc}" -i'
set -g escape-time 10
set -g mouse on
set -g display-time 2200
set -g status on
set -g status-interval 0
set -g status-style 'bg=#21222c,fg=#f8f8f2'
set -g message-style 'bg=#44475a,fg=#f8f8f2'
set -g status-left-length 24
set -g status-left '#[fg=#8be9fd,bold] #S #[default]'
set -g status-right-length 76
set -g status-right '#{{@demo_caption}} '
set -g window-status-format ' #I:#W '
set -g window-status-current-format '#[fg=#282a36,bg=#50fa7b,bold] #I:#W #[default]'
set -g pane-border-style 'fg=#44475a'
set -g pane-active-border-style 'fg=#6272a4'
set -g @tmux-canopy-theme {args.theme}
set -g @tmux-canopy-icon-theme nerdfont
set -g @tmux-canopy-agents {agents_default}
set -g @tmux-canopy-width {sidebar_width}
set -g @tmux-canopy-preview {'on' if args.demo == 'preview' else 'off'}
set -g @tmux-canopy-preview-height 25%
set -g @tmux-canopy-animate {'off' if args.hero else 'on'}
set -g @tmux-canopy-density normal
set -g @tmux-canopy-alerts {alerts_mode}
set -g @tmux-canopy-appearance quiet
set -g @tmux-canopy-git-context branch
set -g @demo_caption ''
run-shell '{ROOT / "tmux-canopy.tmux"}'
''')

        key = '#[fg=#bd93f9,bold]'
        plain = '#[fg=#f8f8f2,nobold]'

        try:
            if args.demo == 'preview':
                shell_pane = tm('-f', str(config), 'new-session', '-d', '-s', 'acme-api', '-x', str(cols), '-y', str(ROWS),
                                '-n', 'main', '-c', str(home / 'acme-api'), '-P', '-F', '#{pane_id}')
                for _ in range(80):
                    if 'acme-api' in tm('capture-pane', '-p', '-t', shell_pane):
                        break
                    time.sleep(.05)
                base = env | {'TMUX': tm('display-message', '-p', '-t', shell_pane, '#{socket_path},#{pid},0')}

                def hook_claude(pane, session, payload):
                    sp.run([str(ROOT / 'scripts' / 'agent-hook'), 'claude'], env=base | {'TMUX_PANE': pane},
                           input=json.dumps({'session_id': session} | payload), capture_output=True, text=True,
                           timeout=10, check=True)

                time.sleep(.5)
            elif args.demo == 'tour':
                editor = tm('-f', str(config), 'new-session', '-d', '-s', 'acme-api', '-x', str(cols), '-y', str(ROWS),
                            '-n', 'editor', '-c', str(home / 'acme-api'),
                            '-P', '-F', '#{pane_id}', str(editor_script))
                api = tm('new-window', '-d', '-t', 'acme-api:', '-n', 'api',
                         '-c', str(home / 'acme-api' / 'src' / 'auth'), '-P', '-F', '#{pane_id}', api_agent)
                srv = tm('new-window', '-d', '-t', 'acme-api:', '-n', 'server',
                         '-c', str(home / 'acme-api'), '-P', '-F', '#{pane_id}', server)
                tm('split-window', '-d', '-v', '-l', '45%', '-t', srv,
                   '-c', str(home / 'acme-api' / 'tests' / 'integration'), tests)
                tm('new-window', '-d', '-t', 'acme-api:', '-n', 'release', '-c', str(home / 'acme-api'), codex)
                web_ui = tm('new-session', '-d', '-s', 'acme-web', '-n', 'ui',
                            '-c', str(home / 'acme-web' / 'src' / 'pages'), '-P', '-F', '#{pane_id}', web_agent)
                tm('split-window', '-d', '-h', '-l', '45%', '-t', web_ui, '-c', str(home / 'acme-web'), git)
                web = tm('new-window', '-d', '-t', 'acme-web:', '-n', 'cache',
                         '-c', str(home / 'projects' / 'web'), '-P', '-F', '#{pane_id}', cache_agent)
                billing = tm('new-session', '-d', '-s', 'billing', '-n', 'webhooks',
                             '-c', str(home / 'projects' / 'payments'), '-P', '-F', '#{pane_id}', billing_agent)
                tm('new-window', '-d', '-t', 'billing:', '-n', 'logs', '-c', str(home / 'projects' / 'payments'), logs)
                tm('new-session', '-d', '-s', 'notes', '-n', 'today', '-c', str(home / 'notes'), notes)
                tm('select-window', '-t', 'acme-api:0')
                tm('select-pane', '-t', editor)
                tm('set-option', '-g', '@demo_caption', f'{key}prefix T{plain}  dock Canopy beside your work')
                for _ in range(60):
                    if tm('display-message', '-p', '-t', editor, '#{pane_current_command}') in ('nvim', 'vim') and \
                       tm('display-message', '-p', '-t', api, '#{pane_current_command}') == 'claude' and \
                       tm('display-message', '-p', '-t', web, '#{pane_current_command}') == 'opencode' and \
                       tm('display-message', '-p', '-t', billing, '#{pane_current_command}') == 'codex':
                        break
                    time.sleep(.05)
                base = env | {'TMUX': tm('display-message', '-p', '-t', api, '#{socket_path},#{pid},0')}

                def hook_claude(pane, session, payload):
                    sp.run([str(ROOT / 'scripts' / 'agent-hook'), 'claude'], env=base | {'TMUX_PANE': pane},
                           input=json.dumps({'session_id': session} | payload), capture_output=True, text=True,
                           timeout=10, check=True)

                def hook_opencode(pane, payload):
                    sp.run([str(ROOT / 'scripts' / 'agent-hook'), 'opencode'], env=base | {'TMUX_PANE': pane},
                           input=json.dumps(payload), capture_output=True, text=True, timeout=10, check=True)

                def hook_codex(pane, session, payload):
                    sp.run([str(ROOT / 'scripts' / 'codex-hook')], env=base | {'TMUX_PANE': pane},
                           input=json.dumps({'session_id': session} | payload), capture_output=True, text=True,
                           timeout=10, check=True)

                # Agents report while agent mode is off, so pressing A reveals them all at once.
                hook_claude(api, 'api', {'hook_event_name': 'SessionStart'})
                hook_claude(api, 'api', {'hook_event_name': 'UserPromptSubmit'})
                hook_claude(api, 'api', {'hook_event_name': 'SubagentStart', 'agent_id': 's1', 'agent_type': 'Explore'})
                hook_claude(api, 'api', {'hook_event_name': 'SubagentStart', 'agent_id': 's2', 'agent_type': 'Plan'})
                hook_claude(web_ui, 'ui', {'hook_event_name': 'SessionStart'})
                hook_claude(web_ui, 'ui', {'hook_event_name': 'UserPromptSubmit'})
                hook_opencode(web, {'type': 'session.created',
                                    'properties': {'sessionID': 'web',
                                                   'info': {'id': 'web', 'directory': str(home / 'projects' / 'web')}}})
                hook_opencode(web, {'type': 'session.status',
                                    'properties': {'sessionID': 'web', 'status': {'type': 'busy'}}})
                with open(tm('display-message', '-p', '-t', web, '#{pane_tty}'), 'wb', buffering=0) as pane:
                    pane.write(b'\r\n\r\n ? Use Redis or memory cache?\r\n')
                hook_opencode(web, {'type': 'question.asked',
                                    'properties': {'sessionID': 'web',
                                                   'questions': [{'question': 'Use Redis or memory cache?'}]}})
                hook_codex(billing, 'billing', {'hook_event_name': 'SessionStart'})
                hook_codex(billing, 'billing', {'hook_event_name': 'UserPromptSubmit'})
                time.sleep(.6)
            elif args.demo == 'walkthrough':
                api = tm('-f', str(config), 'new-session', '-d', '-s', 'acme-api', '-x', str(COLS), '-y', str(ROWS),
                         '-n', 'server', '-c', str(home / 'acme-api' / 'src' / 'auth'),
                         '-P', '-F', '#{pane_id}', api_agent)
                tm('split-window', '-d', '-v', '-l', '50%', '-t', api,
                   '-c', str(home / 'acme-api' / 'tests' / 'integration'), tests)
                tm('new-window', '-d', '-t', 'acme-api:', '-n', 'release', '-c', str(home / 'acme-api'), codex)
                web = tm('new-session', '-d', '-s', 'acme-web', '-n', 'ui',
                         '-c', str(home / 'acme-web' / 'src' / 'pages'),
                         '-P', '-F', '#{pane_id}', web_agent)
                tm('split-window', '-d', '-h', '-l', '50%', '-t', web, '-c', str(home / 'acme-web'), git)
                tm('new-session', '-d', '-s', 'notes', '-n', 'today', '-c', str(home / 'notes'), notes)
                tm('select-pane', '-t', api)
                base = env | {'TMUX': tm('display-message', '-p', '-t', api, '#{socket_path},#{pid},0')}

                def hook_claude(pane, session, payload):
                    sp.run([str(ROOT / 'scripts' / 'agent-hook'), 'claude'], env=base | {'TMUX_PANE': pane},
                           input=json.dumps({'session_id': session} | payload), capture_output=True, text=True,
                           timeout=10, check=True)

                for pane, session in ((api, 'api'), (web, 'web')):
                    hook_claude(pane, session, {'hook_event_name': 'SessionStart'})
                    hook_claude(pane, session, {'hook_event_name': 'UserPromptSubmit'})

            record_socket = SOCKET
            record_target = 'acme-api'
            control = tm

            attach = f'tmux -L {record_socket} attach -t {record_target}'
            term_master = None
            if args.demo == 'tour':
                # The tour clicks the status line, so asciinema runs on a pty this script
                # holds and can write mouse reports into (as tests/status_mouse.py does).
                term_master, term_slave = pty.openpty()
                fcntl.ioctl(term_slave, termios.TIOCSWINSZ, struct.pack('HHHH', ROWS, cols, 0, 0))
                threading.Thread(target=drain_pty, args=(term_master,), daemon=True).start()
                recorder = sp.Popen(['asciinema', 'rec', '--overwrite', '--quiet', '--idle-time-limit', '2',
                                     '--title', 'tmux-canopy', '-c', attach, str(cast)],
                                    stdin=term_slave, stdout=term_slave, stderr=term_slave, env=env,
                                    preexec_fn=lambda: (os.setsid(), fcntl.ioctl(0, termios.TIOCSCTTY, 0)))
            else:
                recorder = sp.Popen(['asciinema', 'rec', '--headless', '--overwrite', '--quiet',
                                     '--window-size', f'{cols}x{ROWS}', '--idle-time-limit', '2',
                                     '--title', 'tmux-canopy', '-c', attach, str(cast)],
                                    env=env)
            control_client = ''
            for _ in range(100):
                control_client = control('list-clients', '-F', '#{client_name}')
                if control_client:
                    break
                time.sleep(.05)
            if not control_client:
                raise RuntimeError('the recorded client did not attach')
            client = control_client

            def keys(*names, pause=.35):
                for name in names:
                    control('send-keys', '-K', '-c', control_client, name)
                    time.sleep(pause)

            def typed(text, pause=.05):
                for char in text:
                    control('send-keys', '-K', '-c', control_client, '-l', char)
                    time.sleep(pause)

            def caption(text):
                tm('set-option', '-g', '@demo_caption', text)
                tm('refresh-client', '-S', '-t', client)

            def find_sidebar():
                for line in tm('list-panes', '-a', '-F', '#{pane_id}|#{@tmux_canopy}').splitlines():
                    pane_id, flag = (line.split('|') + [''])[:2]
                    if flag == '1':
                        return pane_id
                return ''

            if args.demo == 'preview':
                time.sleep(.7)
                caption(f'{key}prefix T{plain}  open Canopy  {key}i{plain}  agent preview')
                keys('C-b', 'T', pause=.15)
                sidebar = ''
                for _ in range(60):
                    sidebar = find_sidebar()
                    if sidebar:
                        break
                    time.sleep(.05)
                if not sidebar:
                    raise RuntimeError('sidebar did not open')
                time.sleep(1.1)
                keys('i', pause=.25)
                time.sleep(.55)

                caption(f'{key}Enter{plain} focus  {key}prefix %{plain}  split into panes')
                keys('Enter', pause=.4)
                typed('git status -sb', pause=.04)
                keys('Enter', pause=.1)
                time.sleep(.55)
                keys('C-b', '%', pause=.18)
                time.sleep(.45)
                caption(f'{key}npm test{plain}  run work in each split')
                typed('npm test', pause=.05)
                keys('Enter', pause=.1)
                time.sleep(.85)
                keys('C-b', '"', pause=.18)
                time.sleep(.35)

                caption(f'{key}claude{plain}  start an agent in its own pane')
                agent_pane = tm('display-message', '-p', '-t', 'acme-api:0', '#{pane_id}')
                typed('claude', pause=.06)
                keys('Enter', pause=.1)
                for _ in range(80):
                    if tm('display-message', '-p', '-t', agent_pane, '#{pane_current_command}') == 'claude':
                        break
                    time.sleep(.04)
                else:
                    raise RuntimeError('the demo agent did not start')
                hook_claude(agent_pane, 'workflow', {'hook_event_name': 'SessionStart'})
                hook_claude(agent_pane, 'workflow', {'hook_event_name': 'UserPromptSubmit'})
                time.sleep(.8)
                sidebar_view = tm('capture-pane', '-p', '-t', sidebar)
                if 'claude' not in sidebar_view:
                    raise RuntimeError(f'agent pane did not appear in sidebar:\n{sidebar_view}')

                caption(f'{key}prefix Space{plain}  cycle layouts around the dock')
                for _ in range(3):
                    keys('C-b', 'Space', pause=.2)
                    time.sleep(.9)

                caption(f'{key}prefix arrows{plain}  move between panes; the dock stays')
                for arrow in ('Left', 'Up', 'Down'):
                    keys('C-b', arrow, pause=.2)
                    time.sleep(.5)

                keys('C-b', 'c', pause=.2)
                time.sleep(.6)
                tm('rename-window', '-t', 'acme-api:1', 'logs')
                typed('git log --oneline -4', pause=.04)
                keys('Enter', pause=.1)
                time.sleep(.9)
                caption(f'{key}prefix n / p{plain}  switch windows; the dock follows')
                keys('C-b', 'p', pause=.2)
                time.sleep(.7)
                keys('C-b', 'n', pause=.2)
                time.sleep(.7)
                if tm('display-message', '-p', '-t', client, '#{window_index}') != '1':
                    raise RuntimeError('new window did not become the active window')

                hook_claude(agent_pane, 'workflow', {'hook_event_name': 'PermissionRequest',
                                                     'tool_name': 'Bash',
                                                     'tool_input': {'command': 'make test',
                                                                    'description': 'Run the integration tests'}})
                time.sleep(.8)
                caption(f'{key}prefix Left{plain} focus  {key}n{plain}  jump to the waiting agent')
                keys('C-b', 'Left', pause=.25)
                time.sleep(.35)
                keys('n', pause=.2)
                time.sleep(1.5)
                if tm('display-message', '-p', '-t', client, '#{window_index}') != '0':
                    raise RuntimeError('n did not jump to the agent window: '
                                       + tm('display-message', '-p', '-t', client, '#{window_index}:#{window_name}'))
                sidebar_view = tm('capture-pane', '-p', '-t', sidebar)
                if 'make test' not in sidebar_view:
                    raise RuntimeError(f'agent request did not show in sidebar:\n{sidebar_view}')
                if 'Agent inspector' not in sidebar_view and 'Needs input' not in sidebar_view:
                    raise RuntimeError(f'agent preview did not stay visible in sidebar:\n{sidebar_view}')
                if args.hero:
                    control('detach-client', '-t', control_client)
                    recorder.wait(timeout=20)
                    if not args.smoke:
                        render_hero(cast, gif, args, output / 'canopy-hero.png', (directory, real_home, str(ROOT)))
                    return
            elif args.demo == 'tour':
                def tree():
                    return tm('capture-pane', '-p', '-t', sidebar)

                def goto(text, pause=.3, limit=40):
                    """Move the selection with j/k until the selected row contains text."""
                    for _ in range(limit):
                        lines = tree().splitlines()
                        selected = next((i for i, line in enumerate(lines) if line.startswith('▌')), None)
                        target = next((i for i, line in enumerate(lines) if text in line), None)
                        if target is None:
                            raise RuntimeError(f'{text!r} is not in the tree:\n' + '\n'.join(lines))
                        if selected == target:
                            return
                        keys('j' if target > selected else 'k', pause=pause)
                    raise RuntimeError(f'could not select {text!r}:\n{tree()}')

                def enter_and_look(hold):
                    """Enter focuses the target; give it time on screen, then return to the sidebar."""
                    keys('Enter', pause=.2)
                    time.sleep(hold)
                    tm('select-pane', '-t', sidebar)
                    time.sleep(.35)

                time.sleep(.9)
                keys('C-b', 'T', pause=.15)
                sidebar = ''
                for _ in range(60):
                    sidebar = find_sidebar()
                    if sidebar:
                        break
                    time.sleep(.05)
                if not sidebar:
                    raise RuntimeError('sidebar did not open')
                time.sleep(1.6)
                shown = tree()
                for needle in ('acme-api', 'acme-web', 'billing', 'notes', 'server', 'release', 'logs'):
                    if needle not in shown:
                        raise RuntimeError(f'{needle} missing from the tree:\n{shown}')

                caption(f'{key}j k{plain}  walk every session, window and pane')
                keys('j', 'j', 'j', 'j', 'j', 'j', pause=.34)
                time.sleep(.5)
                keys('k', 'k', 'k', pause=.34)
                time.sleep(.5)

                caption(f'{key}Enter{plain}  jump to any window; the tree follows you')
                goto('ui')
                time.sleep(.4)
                enter_and_look(1.9)
                goto('release')
                time.sleep(.3)
                enter_and_look(1.5)
                goto('editor')
                time.sleep(.3)
                enter_and_look(1.5)

                def click_tab(window):
                    """Click a window's tab on the status line with a real SGR mouse report."""
                    session = tm('display-message', '-p', '-c', control_client, '#{session_name}')
                    column = len(f' {session} ')  # status-left is ' #S '
                    for line in tm('list-windows', '-t', session, '-F', '#{window_index}:#{window_name}').splitlines():
                        index, name = line.split(':', 1)
                        width = len(f' {index}:{name} ')  # window-status-format, then a one-space separator
                        if name == window:
                            x = column + width // 2 + 1
                            break
                        column += width + 1
                    else:
                        raise RuntimeError(f'no tab for {window!r}')
                    os.write(term_master, f'\x1b[<0;{x};{ROWS}M'.encode())
                    time.sleep(.07)
                    os.write(term_master, f'\x1b[<0;{x};{ROWS}m'.encode())
                    for _ in range(40):
                        if tm('display-message', '-p', '-c', control_client, '#{window_name}') == window:
                            return
                        time.sleep(.05)
                    raise RuntimeError(f'clicking the {window!r} tab at column {x} did not switch to it')

                caption(f'{key}mouse{plain}  click a window tab on the status line')
                time.sleep(.8)
                click_tab('api')
                time.sleep(1.5)
                click_tab('release')
                time.sleep(1.3)
                click_tab('editor')
                time.sleep(1.4)
                tm('select-pane', '-t', sidebar)
                time.sleep(.3)

                caption(f'{key}h l{plain}  fold a branch   {key}H L{plain}  fold all')
                goto('acme-web')
                time.sleep(.4)
                keys('h', pause=1.1)
                keys('l', pause=1.1)
                keys('H', pause=1.4)
                keys('L', pause=1.4)

                caption(f'{key}A{plain}  agent mode on: state, subagents, questions')
                keys('A', pause=.2)
                time.sleep(2.0)
                if 'Explore' not in tree():
                    raise RuntimeError(f'agent mode did not show subagents:\n{tree()}')
                goto('cache')
                time.sleep(1.0)
                caption(f'{key}A{plain}  agent mode off: just the tree')
                keys('A', pause=.2)
                time.sleep(1.8)
                caption(f'{key}A{plain}  and on again')
                keys('A', pause=.2)
                time.sleep(1.8)
                goto('cache')
                caption(f'{key}i{plain}  read the question without leaving your editor')
                keys('i', pause=.25)
                time.sleep(2.2)
                if 'Agent inspector' not in tree():
                    raise RuntimeError(f'inspector did not open:\n{tree()}')
                keys('p', pause=.3)
                goto('editor')
                time.sleep(1.6)
            else:
                def permission():
                    tty = tm('display-message', '-p', '-t', web, '#{pane_tty}')
                    with open(tty, 'wb', buffering=0) as pane:
                        pane.write(b'\r\n\r\n Run make test? [y/N]\r\n')
                    hook_claude(web, 'web', {'hook_event_name': 'PermissionRequest', 'tool_name': 'Bash',
                                             'tool_input': {'command': 'make test'}})

                caption(f'{plain}Navigate sessions, windows, and panes')
                keys('C-b', 'T', pause=.15)
                time.sleep(2)
                caption(f'{key}j k{plain}  browse · {key}h l{plain}  fold branches')
                keys('j', 'j', 'j', 'j', pause=.35)
                keys('h', pause=.6)
                keys('l', pause=.6)
                time.sleep(1.5)
                caption(f'{key}/{plain}  find a pane by name')
                keys('/', pause=.3)
                typed('notes')
                time.sleep(2)
                keys('Escape', pause=.3)
                keys('C-o', pause=.2)
                caption(f'{key}p{plain}  preview without leaving the tree')
                keys('p', pause=.3)
                time.sleep(2.5)
                keys('p', pause=.3)
                caption(f'{plain}Subagents appear beneath their parent')
                hook_claude(api, 'api', {'hook_event_name': 'SubagentStart', 'agent_id': 's1', 'agent_type': 'Explore'})
                time.sleep(.6)
                hook_claude(api, 'api', {'hook_event_name': 'SubagentStart', 'agent_id': 's2', 'agent_type': 'Plan'})
                time.sleep(2.5)
                caption(f'{key}4{plain}  only show work with agents')
                keys('4', pause=.3)
                time.sleep(2)
                caption('')
                permission()
                time.sleep(2.4)
                caption(f'{key}n{plain}  jump to the blocker')
                keys('n', pause=.2)
                time.sleep(2.5)
                caption(f'{plain}Need more space? Open Canopy as a popup')
                keys('C-b', 'T', pause=.15)
                tm('set-option', '-g', '@tmux-canopy-mode', 'popup')
                time.sleep(.7)
                keys('C-b', 'T', pause=.15)
                time.sleep(3)
                caption(f'{key}q / Esc{plain}  close the popup without switching panes')
                time.sleep(2)
            control('detach-client', '-t', control_client)
            recorder.wait(timeout=20)
            # tmux clears the screen on detach. Keep the last real frame so the
            # GIF loops from the product, not a black "detached" terminal.
            with cast.open() as recording:
                header = recording.readline()
                events = recording.readlines()
            if len(events) < 4 or 'detached (from session' not in events[-2]:
                raise RuntimeError('unexpected asciinema ending; inspect the cast before rendering')
            teardown = next((i for i in range(max(0, len(events) - 10), len(events))
                             if f'\\u001b[1;{ROWS}r' in events[i] and '\\u001b[?1l' in events[i]), None)
            if teardown is None:
                raise RuntimeError('tmux screen reset not found; inspect the cast before rendering')
            trimmed = ''.join([header, *events[:teardown]])
            for forbidden in (str(Path(directory).resolve()), str(directory), real_home, str(ROOT)):
                if forbidden and forbidden in trimmed:
                    raise RuntimeError(f'private path leaked into recording: {forbidden}')
            cast.write_text(trimmed)
        finally:
            for socket in (SOCKET, STAGE_SOCKET):
                sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)

    if args.smoke:
        print(f'smoke ok ({args.demo})')
        return
    sp.run(['agg', '--quiet', '--font-family', args.font_family,
            '--font-size', '32' if args.demo == 'tour' else '20', '--line-height', '1.25',
            '--theme', args.theme, '--idle-time-limit', '2', '--fps-cap', '30', '--last-frame-duration', '2',
            '--speed', str(args.speed or (1.25 if args.demo == 'tour' else 1.0)),
            str(cast), str(gif)], check=True)
    print(f'wrote {cast}\nwrote {gif}')
    # A still for the README link and for viewers that do not animate GIFs.
    # The preview poster defaults to the final held workflow frame.
    if args.demo in ('preview', 'tour') and shutil.which('ffmpeg'):
        png = output / f'{still_name}.png'
        if args.poster is None and args.demo == 'preview':
            # The last frame is the held workflow result; timeline seeking can
            # land on the previous frame when it sits just before the hold.
            sp.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-y', '-i', str(gif),
                    '-vf', 'reverse', '-frames:v', '1', str(png)], check=True)
        else:
            poster = 7.5 if args.poster is None else args.poster
            sp.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-y', '-ss', str(poster), '-i', str(gif),
                    '-frames:v', '1', str(png)], check=True)
        print(f'wrote {png}')


def render_hero(cast, gif, args, output, forbidden):
    from PIL import Image, ImageDraw, ImageFilter

    # Stop before detach, replay the setup up to the split beat, and keep the
    # whole workflow from the first split onward.
    lines = cast.read_text().splitlines()
    end = next(i for i in range(len(lines)-1, 0, -1) if '\\u001b[?1l' in lines[i])
    trimmed = '\n'.join(lines[:end]) + '\n'
    if any(path in trimmed for path in forbidden):
        raise RuntimeError('private path leaked into hero recording')
    events = [json.loads(line) for line in lines[1:end]]
    start = next(i for i, event in enumerate(events) if 'split into panes' in event[2])
    opening = ''.join(data for _, kind, data in events[:start] if kind == 'o')
    # The opening replay already has the dock open; fade to the split caption
    # immediately rather than lingering on the earlier caption for two seconds.
    events[start][0] = .25
    events = [[0, 'o', opening], *events[start:]]
    cast.write_text(lines[0] + '\n' + ''.join(json.dumps(event) + '\n' for event in events))
    sp.run(['agg', '--quiet', '--font-family', args.font_family, '--font-size', '32',
            '--line-height', '1.12', '--theme', args.theme, '--fps-cap', '12',
            str(cast), str(gif)], check=True)
    with Image.open(gif) as frames:
        frames.seek(0)
        terminal = frames.convert('RGB')
    w, h = terminal.size
    frame = Image.new('RGB', (w+36, h+82), terminal.getpixel((0, 0)))
    frame.paste(terminal, (18, 70))
    draw = ImageDraw.Draw(frame)
    draw.rectangle((0, 0, frame.width, 54), '#11111b')
    for x, color in zip((32, 68, 104), ('#ff605c', '#ffbd44', '#00ca4e')):
        draw.ellipse((x-10, 17, x+10, 37), color)
    mask = Image.new('L', frame.size)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, frame.width-1, frame.height-1), 25, fill=255)
    poster = Image.new('RGB', (frame.width+128, frame.height+136), '#c9e3f6')
    shadow = Image.new('L', poster.size)
    shadow.paste(155, (64, 86), mask)
    poster.paste('#16233e', (0, 0, *poster.size), shadow.filter(ImageFilter.GaussianBlur(32)))
    poster.paste(frame, (64, 60), mask)
    palette = poster.quantize(256)
    images, delays = [], []
    last_frame = None
    with Image.open(gif) as frames:
        total = frames.n_frames
        for index in range(total):
            frames.seek(index)
            poster.paste(frames.convert('RGB'), (82, 130))
            images.append(poster.quantize(palette=palette, dither=Image.Dither.NONE))
            delays.append(frames.info['duration'])
            if index == total - 1:
                last_frame = poster.copy()
    if last_frame is not None:
        last_frame.save(output)
    images[0].save(output.with_suffix('.gif'), save_all=True, append_images=images[1:],
                   duration=delays, loop=0, optimize=False)


if __name__ == '__main__':
    main()
