#!/usr/bin/env python3
"""SSH panes display remote destinations and title paths instead of local directories or Git branches."""
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess as sp
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ANSI_RE = re.compile(r'\x1b\[[0-9;]*m')


def strip_ansi(text):
    return ANSI_RE.sub('', text)


def write_fake_proc(root, pid, argv, children=()):
    entry = root / str(pid)
    task = entry / 'task' / str(pid)
    task.mkdir(parents=True)
    cmdline = b''.join(arg.encode('utf-8') + b'\0' for arg in argv)
    (entry / 'cmdline').write_bytes(cmdline)
    (task / 'children').write_text(' '.join(str(child) for child in children) + '\n')


def test_unit_and_proc_walk(bash_bin):
    with tempfile.TemporaryDirectory(prefix='canopy-ssh-unit-') as folder:
        proc = Path(folder) / 'proc'
        # Pane 100 (-zsh) -> ssh (200) -> ProxyJump child ssh -W (201).
        # Breadth-first search and -W filtering must pick deploy@prod-api (200), never bastion (201).
        write_fake_proc(proc, 100, ['-zsh'], children=(200,))
        write_fake_proc(proc, 200, ['ssh', '-J', 'bastion.internal', '-o', 'ServerAliveInterval 30',
                                    '-p', '2222', 'deploy@prod-api'], children=(201,))
        write_fake_proc(proc, 201, ['ssh', '-W', 'prod-api:2222', 'bastion.internal'])

        # Pane 300 (zsh) -> sshpass wrapper (301) -> ssh -o "User root" db-primary (302).
        write_fake_proc(proc, 300, ['zsh'], children=(301,))
        write_fake_proc(proc, 301, ['sshpass', '-e', 'ssh', '-o', 'User root', 'db-primary'], children=(302,))
        write_fake_proc(proc, 302, ['ssh', '-o', 'User root', 'db-primary'])

        # Pane 400 (zsh) -> local python script mentioning ssh as an argument (not an ssh client).
        write_fake_proc(proc, 400, ['zsh'], children=(401,))
        write_fake_proc(proc, 401, ['python3', 'deploy.py', 'ssh', 'prod-api'])

        script = f"""
set -euo pipefail
source {shlex.quote(str(ROOT / 'scripts' / 'ssh-lib.sh'))}

check_target() {{
  local expected=$1; shift
  canopy_parse_ssh_args "$@"
  [[ "$CANOPY_SSH_TARGET" == "$expected" ]] || {{
    printf 'expected %s, got %s for: %s\\n' "$expected" "$CANOPY_SSH_TARGET" "$*" >&2
    exit 1
  }}
}}

check_reject() {{
  if canopy_parse_ssh_args "$@"; then
    printf 'expected rejection, got %s for: %s\\n' "$CANOPY_SSH_TARGET" "$*" >&2
    exit 1
  fi
}}

check_target 'prod-api' ssh prod-api
check_target 'deploy@prod-api.internal' ssh deploy@prod-api.internal
check_target 'deploy@prod-api' ssh -l deploy prod-api
check_target 'deploy@prod-api' ssh -vp2222 -ldeploy -i /tmp/id_ed25519 prod-api 'systemctl status api'
check_target 'prod-api' ssh -J jump.host -o StrictHostKeyChecking=no -o 'ServerAliveInterval 30' prod-api
check_target 'prod-api' ssh -J jump.host -o StrictHostKeyChecking=no -o ServerAliveInterval 30 prod-api
check_target 'ops@prod-api' ssh -o User=ops prod-api
check_target 'ops@prod-api' ssh -oUser=ops prod-api
check_target 'ops@prod-api' ssh -o 'User ops' prod-api
check_target 'ops@prod-api' ssh -o User ops prod-api
check_target 'deploy@prod-api' ssh ssh://deploy@prod-api:2222/
check_target '[2001:db8::1]' ssh 'ssh://[2001:db8::1]:2222'
check_target 'prod-api' ssh -- prod-api
check_target 'prod-api' autossh -M 20000 -N prod-api
check_target 'prod-api' autossh -M0 prod-api
check_target 'deploy@prod-box' mosh-client '-#' deploy@prod-box '|' 10.0.0.5 60001

check_reject ssh -W prod-api:22 bastion
check_reject ssh -G prod-api
check_reject ssh -V
check_reject ssh -p 2222

canopy_ssh_remote_path 'deploy@ip-10-0-1-9:/srv/payments' 'macbook.local' 'deploy@prod-api'
[[ "$CANOPY_SSH_PATH" == '/srv/payments' ]]

canopy_ssh_remote_path 'prod-api:~/services/billing' 'macbook.local' 'deploy@prod-api'
[[ "$CANOPY_SSH_PATH" == '~/services/billing' ]]

canopy_ssh_remote_path 'prod-api: ~' 'macbook.local' 'deploy@prod-api'
[[ "$CANOPY_SSH_PATH" == '~' ]]

if canopy_ssh_remote_path 'jmosco@macbook:~/local-repo' 'macbook.local' 'deploy@prod-api'; then
  echo 'stale local host title should have been ignored' >&2
  exit 1
fi

canopy_ssh_remote_path 'jmosco@macbook:/opt/container' 'macbook.local' 'localhost'
[[ "$CANOPY_SSH_PATH" == '/opt/container' ]]

export CANOPY_PROC_ROOT={shlex.quote(str(proc))}
canopy_find_pane_ssh 100
[[ "$CANOPY_SSH_TARGET" == 'deploy@prod-api' && "$CANOPY_SSH_PID" == '200' ]]

canopy_find_pane_ssh 300
[[ "$CANOPY_SSH_TARGET" == 'root@db-primary' && "$CANOPY_SSH_PID" == '302' ]]

if canopy_find_pane_ssh 400; then
  echo 'non-ssh process matched unexpectedly' >&2
  exit 1
fi
"""
        res = sp.run([bash_bin, '-c', script], capture_output=True, text=True, timeout=10)
        assert res.returncode == 0, res.stderr
    print('ok - OpenSSH/autossh/mosh argument parsing, remote title paths, and ProxyJump /proc walk')


def test_live_tmux(bash_bin):
    tmux = shutil.which('tmux')
    git = shutil.which('git')
    ps_bin = shutil.which('ps')
    assert tmux and ps_bin
    socket = f'canopy-ssh-test-{os.getpid()}'
    env = os.environ.copy()
    env.pop('TMUX', None)
    env.pop('TMUX_PANE', None)
    env.update(GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=os.devnull,
               GIT_AUTHOR_NAME='Test', GIT_AUTHOR_EMAIL='test@example.com',
               GIT_COMMITTER_NAME='Test', GIT_COMMITTER_EMAIL='test@example.com')

    with tempfile.TemporaryDirectory(prefix='canopy-ssh-live-') as folder:
        temp = Path(folder).resolve()
        repo = temp / 'local-repo'
        repo.mkdir()
        if git:
            sp.run([git, 'init', '-q', str(repo)], env=env, check=True)
            sp.run([git, '-C', str(repo), 'symbolic-ref', 'HEAD', 'refs/heads/feature/local-only'],
                   env=env, check=True)

        fake_bin = temp / 'bin'
        fake_bin.mkdir()
        # Copying bash to binaries named ssh and autossh gives genuine kernel comm
        # values ("ssh", "autossh") in #{pane_current_command}. Running "-c read"
        # keeps the process alive on its builtin read without forking a foreground
        # child, while OpenSSH's "-c cipher" flag parser skips "read" as the cipher.
        fake_ssh = fake_bin / 'ssh'
        fake_autossh = fake_bin / 'autossh'
        shutil.copy(bash_bin, fake_ssh)
        shutil.copy(bash_bin, fake_autossh)

        ps_log = temp / 'ps-calls'
        ps_wrapper = fake_bin / 'ps'
        ps_wrapper.write_text('#!/bin/sh\nprintf "ps\\n" >> "$CANOPY_PS_LOG"\nexec '
                              + shlex.quote(ps_bin) + ' "$@"\n')
        ps_wrapper.chmod(0o755)

        env['CANOPY_PS_LOG'] = str(ps_log)
        env['PATH'] = str(fake_bin) + ':' + env['PATH']
        env['TMPDIR'] = str(temp)
        state = temp / 'state'
        state.touch()

        def tm(*args):
            p = sp.run([tmux, '-L', socket, *args], env=env, capture_output=True, text=True, timeout=15)
            assert p.returncode == 0, (args, p.stderr)
            return p.stdout.strip()

        try:
            api = tm('-f', '/dev/null', 'new-session', '-d', '-s', 'ops', '-n', 'api',
                     '-x', '120', '-y', '35', '-c', str(repo), '-P', '-F', '#{pane_id}',
                     f'{shlex.quote(str(fake_ssh))} -c read -J bastion -l deploy prod-api')
            web = tm('new-window', '-d', '-t', 'ops:', '-n', 'web', '-c', str(repo),
                     '-P', '-F', '#{pane_id}',
                     f'{shlex.quote(str(fake_ssh))} -c read -l deploy prod-api')
            ssh_mixed = tm('new-session', '-d', '-s', 'mixed', '-n', 'work',
                           '-x', '120', '-y', '35', '-c', str(repo), '-P', '-F', '#{pane_id}',
                           f'{shlex.quote(str(fake_autossh))} -c read -M 0 staging-db')
            local_mixed = tm('split-window', '-d', '-h', '-t', ssh_mixed, '-c', str(repo),
                             '-P', '-F', '#{pane_id}', 'sleep 600')

            assert tm('display-message', '-p', '-t', api, '#{pane_current_command}') == 'ssh'
            assert tm('display-message', '-p', '-t', ssh_mixed, '#{pane_current_command}') == 'autossh'
            local_host = tm('display-message', '-p', '-t', api, '#{host}')

            script_env = env | {
                'TMUX': tm('display-message', '-p', '#{socket_path},#{pid},0'),
                'TMUX_PANE': api,
                'TMUX_CANOPY_STATE': str(state),
            }
            tm('set-option', '-g', '@tmux-canopy-theme', 'mono')
            tm('set-option', '-g', '@tmux-canopy-git-context', 'branch')
            tm('set-option', '-g', '@tmux_canopy_appearance', 'quiet')

            def run(script, *args, **extra):
                p = sp.run([str(ROOT / 'scripts' / script), *args], env=script_env | extra,
                           capture_output=True, text=True, timeout=15)
                assert p.returncode == 0, (script, p.stderr)
                return p.stdout

            def rows(*args, **extra):
                out = {}
                for line in run('tree-source', *args, **extra).splitlines():
                    parts = line.split('\t')
                    out[parts[0]] = strip_ansi(parts[1])
                return out

            def win_key(pane):
                return 'W:' + tm('display-message', '-p', '-t', pane, '#{window_id}:#{session_id}')

            def sess_key(pane):
                return 'S:' + tm('display-message', '-p', '-t', pane, '#{session_id}')

            ops_sess = sess_key(api)
            mixed_sess = sess_key(ssh_mixed)
            api_win = win_key(api)
            web_win = win_key(web)
            mixed_win = win_key(ssh_mixed)

            # 1. Shared SSH destination rolls up to the session heading in quiet mode,
            #    while suppressing the frozen pre-SSH local directory and local Git branch.
            initial = rows()
            assert '⇄ deploy@prod-api' in initial[ops_sess], initial
            assert 'deploy@prod-api' not in initial[api_win] and 'deploy@prod-api' not in initial[web_win], initial
            for key in (ops_sess, api_win, web_win):
                assert 'local-repo' not in initial[key] and 'feature/local-only' not in initial[key], initial

            # Mixed window keeps local Git context on the local pane and SSH target on the SSH pane.
            assert '⇄ staging-db' in initial[f'P:{ssh_mixed}'], initial
            assert 'local-repo' not in initial[f'P:{ssh_mixed}'] and 'feature/local-only' not in initial[f'P:{ssh_mixed}']
            if git:
                assert 'feature/local-only' in initial[f'P:{local_mixed}'], initial
            assert 'staging-db' not in initial[mixed_win] and 'staging-db' not in initial[mixed_sess], initial
            print('ok - SSH panes replace frozen local folders and Git branches and roll up cleanly')

            # 2. Steady-state refreshes reuse the live SSH PID cache without spawning ps.
            ps_log.write_text('')
            cached = rows()
            assert cached[ops_sess] == initial[ops_sess]
            assert ps_log.read_text() == '', f'expected zero ps calls on cached refresh, got {ps_log.read_text()!r}'
            print('ok - live SSH PID cache avoids process scans on subsequent refreshes')

            # 3. Stale local host titles are ignored; remote prompt titles add :folder.
            if local_host:
                tm('select-pane', '-t', api, '-T', f'{local_host}:~/local-repo')
                stale = rows()
                assert 'local-repo' not in stale[ops_sess] and 'local-repo' not in stale[api_win], stale

            tm('select-pane', '-t', api, '-T', 'deploy@ip-10-0-1-9:/srv/payments')
            tm('select-pane', '-t', web, '-T', 'deploy@ip-10-0-2-4:~')
            with_paths = rows()
            assert 'deploy@prod-api' not in with_paths[ops_sess], 'distinct remote paths must not roll up as identical'
            assert '⇄ deploy@prod-api:payments' in with_paths[api_win], with_paths
            assert '⇄ deploy@prod-api' in with_paths[web_win] and ':~' not in with_paths[web_win], with_paths

            tm('set-option', '-g', '@tmux-canopy-density', 'detailed')
            detailed = rows()
            assert '⇄ deploy@prod-api:/srv/payments' in detailed[api_win], detailed
            assert '⇄ deploy@prod-api:~' in detailed[web_win], detailed
            tm('set-option', '-g', '@tmux-canopy-density', 'normal')
            print('ok - remote paths extract from pane_title while ignoring stale local titles')

            # 4. Icon themes, appearances, labels=places, directory toggle, narrow width, and quick switcher.
            tm('set-option', '-g', '@tmux_canopy_icon_theme', 'ascii')
            ascii_rows = rows()
            assert '[ssh:deploy@prod-api:payments]' in ascii_rows[api_win], ascii_rows
            tm('set-option', '-g', '@tmux_canopy_icon_theme', 'nerd')
            nerd_rows = rows()
            assert '\U000f08b9 deploy@prod-api:payments' in nerd_rows[api_win], nerd_rows
            tm('set-option', '-g', '@tmux_canopy_icon_theme', 'unicode')

            tm('set-option', '-g', '@tmux_canopy_appearance', 'places')
            places_rows = rows()
            dir_rows = [text for key, text in places_rows.items() if key.startswith('DIR:')]
            assert any('⇄ deploy@prod-api:payments' in text for text in dir_rows), places_rows
            assert any('⇄ staging-db' in text for text in dir_rows), places_rows

            tm('set-option', '-g', '@tmux_canopy_appearance', 'classic')
            classic_rows = rows()
            assert any('⇄ deploy@prod-api:payments' in text for key, text in classic_rows.items()
                       if key in (api_win, f'P:{api}')), classic_rows

            tm('set-option', '-g', '@tmux_canopy_appearance', 'quiet')
            tm('set-option', '-g', '@tmux-canopy-directory', 'off')
            no_dir = rows()
            assert '⇄ deploy@prod-api' in no_dir[api_win] and ':payments' not in no_dir[api_win], no_dir
            tm('set-option', '-g', '@tmux-canopy-directory', 'on')

            tm('set-option', '-g', '@tmux-canopy-labels', 'places')
            tm('rename-window', '-t', api, 'ssh')
            tm('set-option', '-w', '-t', api, 'automatic-rename', 'on')
            place_labels = rows()
            assert 'local-repo' not in place_labels[ops_sess], place_labels
            assert '⇄ deploy@prod-api:payments' in place_labels[api_win], place_labels
            assert '⇄ deploy@prod-api' in place_labels[web_win], place_labels
            assert '⇄ staging-db' in place_labels[f'P:{ssh_mixed}'], place_labels
            tm('set-option', '-g', '@tmux-canopy-labels', 'tmux')
            tm('rename-window', '-t', api, 'api')

            switcher_out = strip_ansi(run('tree-source', '--switcher'))
            assert '⇄ deploy@prod-api:/srv/payments' in switcher_out and 'local-repo' not in switcher_out.splitlines()[0]

            tm('set-option', '-g', 'window-size', 'manual')
            tm('resize-window', '-t', api, '-x', '42', '-y', '35')
            medium = rows()
            assert '⇄ prod-api:payments' in medium[api_win] and 'deploy@' not in medium[api_win], medium
            tm('resize-window', '-t', api, '-x', '34', '-y', '35')
            compact = rows()
            assert '⇄ prod-api' in compact[api_win] and ':payments' not in compact[api_win], compact
            tm('resize-window', '-t', api, '-x', '24', '-y', '35')
            narrow = rows()
            assert 'prod-api' not in narrow[api_win], narrow
            tm('resize-window', '-t', api, '-x', '120', '-y', '35')
            print('ok - appearances, icon sets, place labels, switcher, and width step-down handle SSH places')

            # 5. Pane, window, and agent previews show SSH destination instead of frozen local directory/Git.
            pane_prev = strip_ansi(run('pane-preview', api, FZF_PREVIEW_LINES='12', FZF_PREVIEW_COLUMNS='80'))
            assert 'SSH: deploy@prod-api:/srv/payments' in pane_prev, pane_prev
            assert 'Path:' not in pane_prev and 'feature/local-only' not in pane_prev, pane_prev

            win_prev = strip_ansi(run('tree-preview', api_win, FZF_PREVIEW_LINES='12', FZF_PREVIEW_COLUMNS='80'))
            assert 'SSH: deploy@prod-api:/srv/payments' in win_prev, win_prev
            assert 'local-repo' not in win_prev and 'feature/local-only' not in win_prev, win_prev

            agent_prev = strip_ansi(run('agent-preview', f'P:{api}', FZF_PREVIEW_LINES='12', FZF_PREVIEW_COLUMNS='80'))
            assert 'SSH: deploy@prod-api:/srv/payments' in agent_prev, agent_prev
            assert 'feature/local-only' not in agent_prev, agent_prev
            print('ok - pane, window, and agent previews report SSH destination without stale local Git info')

            # 6. Reconnecting to a new SSH target updates the cached destination immediately.
            tm('respawn-pane', '-k', '-t', ssh_mixed,
               f'{shlex.quote(str(fake_autossh))} -c read -M 0 prod-replica')
            reconnected = rows()
            assert '⇄ prod-replica' in reconnected[f'P:{ssh_mixed}'] and 'staging-db' not in reconnected[f'P:{ssh_mixed}']
            print('ok - SSH target refreshes when a pane reconnects to another host')

            # 7. Tree SSH filter (F -> ssh / @tmux-canopy-filter ssh) keeps only SSH panes and parents.
            local_only = tm('new-session', '-d', '-s', 'docs', '-n', 'notes',
                            '-x', '120', '-y', '35', '-c', str(repo),
                            '-P', '-F', '#{pane_id}', 'sleep 600')
            docs_sess = sess_key(local_only)
            assert docs_sess in rows()
            run('tree-filter', 'ssh')
            filtered = rows(TMUX_CANOPY_HEADER='1')
            assert 'Tree · SSH' in filtered['H:'], filtered
            assert docs_sess not in filtered, filtered
            assert f'P:{local_mixed}' not in filtered and f'P:{ssh_mixed}' in filtered, filtered
            assert api_win in filtered and web_win in filtered, filtered
            mixed_sid = tm('display-message', '-p', '-t', ssh_mixed, '#{session_id}')
            assert run('tree-source', '--focus-target', mixed_win) == f'P:{ssh_mixed}\t{mixed_sid}\n'
            assert run('tree-source', '--focus-target', docs_sess) == ''
            run('tree-filter', 'clear')
            assert docs_sess in rows()
            print('ok - SSH tree filter isolates active SSH panes and resolves parent focus targets')

            # 8. Host-grouped SSH list drawer and conditional preview-mode (i) cycling.
            sidebar = tm('split-window', '-d', '-h', '-b', '-l', '42', '-t', api,
                         '-P', '-F', '#{pane_id}', 'sleep 600')
            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy', '1')
            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy_target', api)
            tm('set-option', '-p', '-t', ssh_mixed, '@tmux_canopy_notice_pane_bell', '1')
            sidebar_env = {'TMUX_PANE': sidebar}

            # With agent mode off and SSH panes open, i toggles Terminal preview <-> SSH list.
            tm('set-option', '-g', '@tmux-canopy-agents', 'off')
            fzf_action = run('preview-mode', '--fzf', **sidebar_env)
            assert 'change-preview-label( SSH list )' in fzf_action, fzf_action
            assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == 'ssh'

            ps_log.write_text('')
            drawer = strip_ansi(run('sidebar-preview', f'P:{api}',
                                    FZF_PREVIEW_LINES='12', FZF_PREVIEW_COLUMNS='60', **sidebar_env))
            assert ps_log.read_text() == '', f'expected zero ps forks on warm SSH drawer, got {ps_log.read_text()!r}'
            d_lines = drawer.splitlines()
            assert '3 SSH panes · 2 hosts · 1 unread' in d_lines[0], d_lines
            # Unread bell host sorts ahead of active host; deploy@prod-api groups both ops windows.
            prod_rep_idx = next(i for i, line in enumerate(d_lines) if '⇄ prod-replica' in line)
            prod_api_idx = next(i for i, line in enumerate(d_lines) if '⇄ deploy@prod-api (2)' in line)
            assert prod_rep_idx < prod_api_idx, d_lines
            assert any('mixed:0.0 work' in line and line.rstrip().endswith('⍾') for line in d_lines), d_lines
            assert any('● ops:0 api  /srv/payments' in line for line in d_lines), d_lines
            assert any('  ops:1 web  ~' in line for line in d_lines), d_lines

            # Row and column budgets hold across tiny heights, overflow, and ASCII icons.
            for height in (1, 2, 4, 5, 12):
                clipped = strip_ansi(run('sidebar-preview', f'P:{api}',
                                         FZF_PREVIEW_LINES=str(height), FZF_PREVIEW_COLUMNS='26',
                                         **sidebar_env)).splitlines()
                assert 0 < len(clipped) <= height, (height, clipped)
                assert all(len(line) <= 26 for line in clipped), (height, clipped)
            short_drawer = strip_ansi(run('sidebar-preview', f'P:{api}',
                                          FZF_PREVIEW_LINES='4', FZF_PREVIEW_COLUMNS='60',
                                          **sidebar_env)).splitlines()
            assert len(short_drawer) == 4 and short_drawer[-1].strip() == '… +2 more', short_drawer

            tm('set-option', '-g', '@tmux_canopy_icon_theme', 'ascii')
            ascii_drawer = strip_ansi(run('sidebar-preview', f'P:{api}',
                                          FZF_PREVIEW_LINES='12', FZF_PREVIEW_COLUMNS='60', **sidebar_env))
            assert '[ssh:deploy@prod-api] (2)' in ascii_drawer and '> ops:0 api' in ascii_drawer, ascii_drawer
            tm('set-option', '-g', '@tmux_canopy_icon_theme', 'unicode')

            # Second press with agent mode off returns to Terminal preview.
            fzf_back = run('preview-mode', '--fzf', **sidebar_env)
            assert 'change-preview-label( Terminal preview )' in fzf_back, fzf_back
            assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == 'terminal'

            # With agent mode on and SSH panes open, i cycles terminal -> agent -> agents -> ssh -> terminal.
            tm('set-option', '-g', '@tmux-canopy-agents', 'on')
            expected_cycle = ('agent', 'agents', 'ssh', 'terminal')
            for expected_mode in expected_cycle:
                run('preview-mode', **sidebar_env)
                assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == expected_mode

            # Once all SSH panes exit, SSH list reports empty cleanly and leaves the i cycle.
            tm('set-option', '-pq', '-t', sidebar, '@tmux_canopy_preview_mode', 'ssh')
            for ssh_pane in (api, web, ssh_mixed):
                tm('respawn-pane', '-k', '-t', ssh_pane, 'sleep 600')
            empty_drawer = strip_ansi(run('sidebar-preview', f'P:{api}',
                                          FZF_PREVIEW_LINES='6', FZF_PREVIEW_COLUMNS='60', **sidebar_env))
            assert 'No active SSH sessions across panes.' in empty_drawer, empty_drawer
            run('preview-mode', **sidebar_env)
            assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == 'terminal'
            for expected_mode in ('agent', 'agents', 'terminal'):
                run('preview-mode', **sidebar_env)
                assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == expected_mode
            tm('set-option', '-g', '@tmux-canopy-agents', 'off')
            run('preview-mode', **sidebar_env)
            assert tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_preview_mode') == 'terminal'
            print('ok - host-grouped SSH list drawer and conditional i cycling work with and without agent mode')
        finally:
            sp.run([tmux, '-L', socket, 'kill-server'], env=env, capture_output=True)


def main():
    bash_bin = shutil.which('bash')
    assert bash_bin
    test_unit_and_proc_walk(bash_bin)
    test_live_tmux(bash_bin)


if __name__ == '__main__':
    main()
