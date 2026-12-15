#!/usr/bin/env python3
"""Exercise optional integration ownership and TPM-style entrypoint loading."""
import json
import os
from pathlib import Path
import pty
import shutil
import subprocess as sp
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(*args, env, ok=True):
    result = sp.run(args, env=env, capture_output=True, text=True, timeout=30)
    if ok:
        assert result.returncode == 0, (args, result.stdout, result.stderr)
    return result


with tempfile.TemporaryDirectory(prefix="canopy-setup-", ignore_cleanup_errors=True) as temp:
    home = Path(temp)
    env = os.environ.copy()
    env["HOME"] = temp
    env["CODEX_HOME"] = str(home / "custom codex")
    env["CLAUDE_CONFIG_DIR"] = str(home / "custom claude")
    env["AGY_CONFIG_DIR"] = str(home / "custom agy")
    env["AGY_HOOKS_PATH"] = str(home / "agy hooks.json")
    env["PI_CODING_AGENT_DIR"] = str(home / "custom pi")
    env["XDG_CONFIG_HOME"] = str(home / "config")
    env.pop("TMUX", None)
    env.pop("TMUX_PANE", None)
    codex = Path(env["CODEX_HOME"]) / "hooks.json"
    codex.parent.mkdir(parents=True)
    codex.write_text(json.dumps({"notify": ["user"], "hooks": {"Stop": [{"hooks": [{"command": "/usr/bin/other", "type": "command"}]}]}}))
    claude_link = Path(env["CLAUDE_CONFIG_DIR"]) / "settings.json"
    claude_target = home / "dotfiles" / "claude-settings.json"
    claude_link.parent.mkdir(parents=True)
    claude_target.parent.mkdir(parents=True)
    claude_target.write_text('{"theme": "dark"}\n')
    claude_link.symlink_to(claude_target)
    agy_hooks = Path(env["AGY_HOOKS_PATH"])
    agy_hooks.write_text(json.dumps({"other-hook": {"Stop": [{"type": "command", "command": "/usr/bin/other"}]}}))
    legacy_agy = Path(env["AGY_CONFIG_DIR"]) / "settings.json"
    legacy_agy.parent.mkdir(parents=True)
    legacy_agy.write_text(json.dumps({"theme": "dark", "hooks": {
        "SessionStart": [{"hooks": [{"type": "command", "command": str(ROOT / "scripts" / "agent-hook") + " agy"}]}]}}))
    cursor = home / ".cursor" / "hooks.json"
    cursor.parent.mkdir(parents=True)
    cursor.write_text(json.dumps({"version": 1, "hooks": {
        "stop": [{"command": "/usr/bin/other-cursor-hook", "timeout": 5}]}}))

    cli = str(ROOT / "canopy")
    assert "legacy install" in run(cli, "integration", "status", "agy", env=env).stdout
    before = codex.read_text()
    run(cli, "integration", "install", "codex", "--dry-run", env=env)
    assert codex.read_text() == before
    installed = run(cli, "integration", "install", "codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent", env=env)
    assert "set -g @tmux-canopy-agents on" in installed.stdout
    first = codex.read_text()
    data = json.loads(first)
    assert data["notify"] == ["user"]
    assert claude_link.is_symlink() and json.loads(claude_target.read_text())["theme"] == "dark"
    assert any(action["command"] == "/usr/bin/other" for group in data["hooks"]["Stop"] for action in group["hooks"])
    assert str(ROOT / "scripts" / "codex-hook") in first
    assert "SubagentStart" in data["hooks"] and "SubagentStop" in data["hooks"]
    agy_data = json.loads(agy_hooks.read_text())
    agy_block = agy_data["tmux-canopy"]
    assert set(agy_block) == {"PreInvocation", "PostInvocation", "PostToolUse", "Stop"}
    assert agy_block["PreInvocation"][0]["command"].endswith(" agy PreInvocation")
    assert "hooks" not in agy_block["PreInvocation"][0]
    assert agy_block["PostInvocation"][0]["command"].endswith(" agy PostInvocation")
    assert agy_block["PostToolUse"][0]["matcher"] == "*"
    assert agy_block["Stop"][0]["command"].endswith(" agy Stop")
    assert agy_data["other-hook"]["Stop"][0]["command"] == "/usr/bin/other"
    assert json.loads(legacy_agy.read_text()) == {"theme": "dark"}
    cursor_data = json.loads(cursor.read_text())
    assert cursor_data["version"] == 1
    assert cursor_data["hooks"]["stop"][0] == {"command": "/usr/bin/other-cursor-hook", "timeout": 5}
    cursor_hook_cmd = str(ROOT / "scripts" / "agent-hook") + " cursor-agent"
    for event in ("sessionStart", "beforeSubmitPrompt", "sessionEnd", "subagentStart"):
        assert cursor_data["hooks"][event] == [{"command": cursor_hook_cmd, "timeout": 3}]
    assert cursor_data["hooks"]["stop"][1] == {"command": cursor_hook_cmd, "timeout": 3, "loop_limit": None}
    assert cursor_data["hooks"]["subagentStop"] == [{"command": cursor_hook_cmd, "timeout": 3, "loop_limit": None}]
    codex.write_text(first.replace(str(ROOT), "/previous/install"))
    assert "outdated path" in run(cli, "integration", "status", "codex", env=env).stdout
    cursor.write_text(cursor.read_text().replace(str(ROOT), "/previous/install"))
    assert "outdated path" in run(cli, "integration", "status", "cursor-agent", env=env).stdout
    # Both merged formats classify the same way: one event without Canopy's
    # reporter is partial, and a file with only the user's hooks is absent.
    codex_data = json.loads(first)
    codex_data["hooks"].pop(next(iter(codex_data["hooks"])))
    codex.write_text(json.dumps(codex_data))
    assert "partial" in run(cli, "integration", "status", "codex", env=env).stdout
    cursor_partial = json.loads(cursor.read_text())
    cursor_partial["hooks"].pop("sessionStart")
    cursor.write_text(json.dumps(cursor_partial))
    assert "partial" in run(cli, "integration", "status", "cursor-agent", env=env).stdout
    codex.write_text(json.dumps({"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "/usr/bin/mine"}]}]}}))
    cursor.write_text(json.dumps({"version": 1, "hooks": {"stop": [{"command": "/usr/bin/mine"}]}}))
    assert "absent" in run(cli, "integration", "status", "codex", env=env).stdout
    assert "absent" in run(cli, "integration", "status", "cursor-agent", env=env).stdout
    codex.write_text(first.replace(str(ROOT), "/previous/install"))
    cursor.write_text(json.dumps(cursor_data, indent=2, ensure_ascii=False).replace(str(ROOT), "/previous/install") + "\n")
    run(cli, "integration", "install", "codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent", env=env)
    assert codex.read_text() == first
    assert cursor.read_text() == json.dumps(cursor_data, indent=2, ensure_ascii=False) + "\n"
    result = run(cli, "integration", "status", env=env)
    assert all(f"{kind:12} installed" in result.stdout for kind in
               ("codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent"))
    plugin = Path(env["XDG_CONFIG_HOME"]) / "opencode/plugins/canopy-agent-state.js"
    if shutil.which("node"):
        # Exercise the installed module without sending fixture events to tmux.
        run("node", "--input-type=module", "-e", """
            import assert from 'node:assert/strict';
            import { pathToFileURL } from 'node:url';
            import childProcess from 'node:child_process';
            import { EventEmitter } from 'node:events';
            import { syncBuiltinESMExports } from 'node:module';
            const reports = [];
            childProcess.spawn = () => {
                const child = new EventEmitter();
                child.stdin = new EventEmitter();
                child.stdin.end = body => {
                    reports.push(JSON.parse(body));
                    child.emit('close');
                };
                return child;
            };
            syncBuiltinESMExports();
            const { default: plugin } = await import(pathToFileURL(process.argv[1]));
            assert.equal(plugin.id, 'canopy-agent-state');
            assert.equal(typeof (await plugin.server({})).event, 'function');
            const location = { directory: '/repo' };
            let signal, finish;
            const done = new Promise(resolve => finish = resolve);
            const stop = plugin.setup({ location, event: { async *subscribe(options) {
                signal = options.signal;
                for (const [type, extra] of [
                    ['session.execution.started', {}],
                    ['session.renamed', {title: 'Fix layout'}],
                    ['form.created', {form: {id: 'q', sessionID: 's', title: 'Which?'}}],
                    ['form.replied', {id: 'q', answer: 'private'}],
                    ['session.execution.succeeded', {}],
                ]) {
                    assert(options.types.includes(type));
                    yield { type, location, data: {sessionID: 's', ...extra} };
                }
                finish();
            }}});
            await done;
            stop();
            assert(signal.aborted);
            assert.deepEqual(reports.map(e => e.type), [
                'session.next.prompted', 'session.updated', 'question.asked', 'question.replied', 'session.idle']);
            assert.deepEqual(reports[1].properties.info, {id: 's', title: 'Fix layout'});
            assert.equal(reports[2].properties.metadata.description, 'Which?');
            assert.deepEqual(reports[3].properties, {sessionID: 's', requestID: 'q'});
        """, str(plugin), env=env)
    plugin.write_text(plugin.read_text() + "\n// user change\n")
    result = run(cli, "integration", "uninstall", "opencode", env=env, ok=False)
    assert result.returncode != 0 and "review it manually" in result.stderr
    plugin.write_text(plugin.read_text().removesuffix("\n// user change\n"))
    run(cli, "integration", "uninstall", "codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent", env=env)
    restored = json.loads(codex.read_text())
    assert restored["notify"] == ["user"]
    assert restored["hooks"] == {"Stop": [{"hooks": [{"command": "/usr/bin/other", "type": "command"}]}]}
    assert claude_link.is_symlink() and json.loads(claude_target.read_text()) == {"theme": "dark"}
    assert not plugin.exists()
    assert "tmux-canopy" not in json.loads(agy_hooks.read_text())
    assert "other-hook" in json.loads(agy_hooks.read_text())
    assert json.loads(legacy_agy.read_text()) == {"theme": "dark"}
    assert list(codex.parent.glob("hooks.json.canopy-backup-*"))
    cursor_restored = json.loads(cursor.read_text())
    assert cursor_restored == {"version": 1, "hooks": {
        "stop": [{"command": "/usr/bin/other-cursor-hook", "timeout": 5}]}}
    print("ok - integrations install idempotently, preserve unrelated settings, and uninstall only owned entries")

    # Copilot and Grok load every file in their hooks directory, so Canopy
    # installs a file of its own beside the user's and never edits theirs.
    env["GROK_HOME"] = str(home / "custom grok")
    copilot_user = home / ".copilot" / "hooks" / "mine.json"
    copilot_user.parent.mkdir(parents=True)
    copilot_user.write_text('{"version": 1, "hooks": {}}\n')
    owned = {"copilot": home / ".copilot" / "hooks" / "canopy.json",
             "grok": Path(env["GROK_HOME"]) / "hooks" / "canopy.json"}
    run(cli, "integration", "install", "copilot", "grok", env=env)
    copilot_hooks = json.loads(owned["copilot"].read_text())
    assert copilot_hooks["version"] == 1
    assert copilot_hooks["hooks"]["agentStop"] == [{"type": "command", "bash": str(ROOT / "scripts" / "agent-hook") +
                                                    " copilot agentStop", "timeoutSec": 3}]
    grok_hooks = json.loads(owned["grok"].read_text())
    assert grok_hooks["hooks"]["Stop"] == [{"hooks": [{"type": "command", "command": str(ROOT / "scripts" / "agent-hook") +
                                                       " grok", "timeout": 3}]}]
    assert grok_hooks["hooks"]["Notification"][0]["matcher"] == "permission_prompt"
    assert "already installed" in run(cli, "integration", "install", "copilot", env=env).stdout
    status = run(cli, "integration", "status", "copilot", "grok", env=env).stdout
    assert f"{'copilot':12} installed" in status and f"{'grok':12} installed" in status, status
    owned["grok"].write_text(owned["grok"].read_text().replace(str(ROOT), "/previous/install"))
    assert "outdated path" in run(cli, "integration", "status", "grok", env=env).stdout
    run(cli, "integration", "install", "grok", env=env)
    assert json.loads(owned["grok"].read_text()) == grok_hooks
    owned["copilot"].write_text(owned["copilot"].read_text().replace('"timeoutSec": 3', '"timeoutSec": 9', 1))
    assert "modified" in run(cli, "integration", "status", "copilot", env=env).stdout
    result = run(cli, "integration", "uninstall", "copilot", env=env, ok=False)
    assert result.returncode != 0 and "review it manually" in result.stderr and owned["copilot"].exists()
    owned["copilot"].write_text(owned["copilot"].read_text().replace('"timeoutSec": 9', '"timeoutSec": 3', 1))
    run(cli, "integration", "uninstall", "copilot", "grok", env=env)
    assert not owned["copilot"].exists() and not owned["grok"].exists()
    assert copilot_user.read_text() == '{"version": 1, "hooks": {}}\n'
    print("ok - Copilot and Grok hooks live in a file Canopy owns beside the user's")

    for answer in ("", "all"):
        master, slave = pty.openpty()
        try:
            os.write(master, (answer + "\n").encode())
            result = sp.run([cli, "setup"], env=env, stdin=slave,
                            capture_output=True, text=True, timeout=30)
            assert result.returncode == 0, (result.stdout, result.stderr)
            assert "Agents to install" in result.stdout
        finally:
            os.close(slave)
            os.close(master)
        if not answer:
            assert json.loads(codex.read_text()) == restored
    status = run(cli, "integration", "status", env=env).stdout
    assert all(f"{kind:12} installed" in status for kind in
               ("codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent"))
    run(cli, "integration", "uninstall", "codex", "claude", "gemini", "agy", "pi", "omp", "opencode", "cursor-agent",
        "copilot", "grok", env=env)
    assert json.loads(codex.read_text()) == restored
    assert json.loads(cursor.read_text()) == cursor_restored
    print("ok - dry-run, interactive setup cancellation, all-agent setup and removal")

    stable_link = home / "stable link" / "tmux-canopy"
    stable_link.parent.mkdir(parents=True)
    stable_link.symlink_to(ROOT)
    stable_env = env | {"TMUX_CANOPY_INSTALL_ROOT": str(stable_link)}
    run(cli, "integration", "install", "claude", "copilot", "agy", "opencode", env=stable_env)
    assert str(stable_link) in claude_target.read_text() and str(ROOT) not in claude_target.read_text()
    assert str(stable_link) in (home / ".copilot" / "hooks" / "canopy.json").read_text()
    assert str(stable_link) in agy_hooks.read_text()
    assert str(stable_link) in (Path(env["XDG_CONFIG_HOME"]) / "opencode" / "plugins" / "canopy-agent-state.js").read_text()
    stable_status = run(cli, "integration", "status", "claude", "copilot", "agy", "opencode", env=stable_env).stdout
    assert all(f"{kind:12} installed" in stable_status for kind in ("claude", "copilot", "agy", "opencode")), stable_status
    run(cli, "integration", "uninstall", "claude", "copilot", "agy", "opencode", env=stable_env)
    print("ok - TMUX_CANOPY_INSTALL_ROOT preserves stable symlink paths across Nix store updates")

    codex.write_text("{invalid")
    result = run(cli, "integration", "install", "codex", env=env, ok=False)
    assert result.returncode != 0 and codex.read_text() == "{invalid"
    print("ok - invalid JSON and modified extension files are left untouched")

    socket = f"canopy-tpm-test-{os.getpid()}"
    tm = lambda *args: run("tmux", "-L", socket, *args, env=env).stdout.strip()
    try:
        pane = tm("-f", "/dev/null", "new-session", "-d", "-P", "-F", "#{pane_id}", "sleep 120")
        env["TMUX"] = tm("display-message", "-p", "-t", pane, "#{socket_path},#{pid},0")
        for entrypoint in sorted(ROOT.glob("*.tmux")):
            if entrypoint.name.startswith("tmux-"):
                run(str(entrypoint), env=env)
        assert tm("show-option", "-gqv", "@tmux_canopy_loaded_path") == str(ROOT)
        keys = tm("list-keys", "-T", "prefix")
        assert "scripts/toggle" in keys
        doctor = run(cli, "doctor", env=env, ok=False)
        assert "Canopy-owned tmux configuration" in doctor.stdout
        assert "Agent awareness: default off" in doctor.stdout
        assert "Agent integrations:" in doctor.stdout
        assert "Reporter self-test (stubbed tmux, real report path):\n  OK" in doctor.stdout, doctor.stdout
        assert "Agents running in tmux panes:" in doctor.stdout
        assert "binding: prefix + T" in doctor.stdout
        assert "monitor-activity" in doctor.stdout
        print("ok - TPM-style loading uses one Canopy entrypoint and doctor reports owned tmux settings")
    finally:
        sp.run(("tmux", "-L", socket, "kill-server"), env=env, capture_output=True)
