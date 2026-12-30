#!/usr/bin/env python3
"""Window/session actions: unlink link counts, per-session status toggles, and dock parking width."""
import fcntl
import os
from pathlib import Path
import pty
import shutil
import struct
import subprocess as sp
import tempfile
import termios
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
socket = f'canopy-window-actions-{os.getpid()}'
env = {k: v for k, v in os.environ.items() if k not in ('TMUX', 'TMUX_PANE')}
env['TERM'] = 'xterm-256color'


def tm(*args):
    result = sp.run(['tmux', '-L', socket, *args], env=env, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, (args, result.stderr)
    return result.stdout.strip()


def wait(predicate, description):
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(.05)
    raise AssertionError(description)


def main():
    executable = shutil.which('tmux')
    with tempfile.TemporaryDirectory(prefix='canopy-window-actions-') as directory:
        state = Path(directory) / 'state'
        state.touch()
        master = process = None
        try:
            tm('-f', '/dev/null', 'new-session', '-d', '-s', 'lnk', '-x', '120', '-y', '30', 'sleep 600')
            window = tm('display-message', '-p', '-t', 'lnk:0', '#{window_id}')
            origin = tm('display-message', '-p', '-t', 'lnk:0', '#{session_id}')
            script_env = env | {'TMUX': tm('display-message', '-p', '-t', 'lnk:0', '#{socket_path},#{pid},0'),
                                'TMUX_CANOPY_STATE': str(state)}

            def action(*args):
                result = sp.run([str(ROOT / 'scripts/tree-action'), *args], env=script_env,
                                capture_output=True, text=True, timeout=15)
                assert result.returncode == 0, (args, result.stderr)
                return result.stdout

            def links():
                return tm('display-message', '-p', '-t', window, '#{window_linked_sessions}')

            # A window linked into ten sessions is still linked; the old
            # [2-9][0-9]* pattern rejected every count from 10 to 19.
            for i in range(10):
                tm('new-session', '-d', '-s', f'x{i}', 'sleep 600')
                tm('link-window', '-s', window, '-t', f'x{i}:')
            assert links() == '11'
            action('unlink', f'W:{window}:{origin}')
            assert links() == '10', links()
            for i in range(9):
                sid = tm('display-message', '-p', '-t', f'x{i}:', '#{session_id}')
                action('unlink', f'W:{window}:{sid}')
            assert links() == '1', links()
            last = tm('display-message', '-p', '-t', 'x9:', '#{session_id}')
            action('unlink', f'W:{window}:{last}')
            assert links() == '1', 'the last occurrence must not be unlinked'
            print('ok - unlink accepts ten linked sessions and refuses the last occurrence')

            # toggle-status is session-scoped: a menu action on one session
            # must not change the status line of any other.
            tm('new-session', '-d', '-s', 'a', 'sleep 600')
            tm('new-session', '-d', '-s', 'b', 'sleep 600')
            tm('set-option', '-g', 'status', 'on')
            sa = tm('display-message', '-p', '-t', 'a:', '#{session_id}')
            sb = tm('display-message', '-p', '-t', 'b:', '#{session_id}')
            action('toggle-status', f'S:{sa}')
            assert tm('display-message', '-p', '-t', 'a:', '#{status}') == 'off'
            assert tm('display-message', '-p', '-t', 'b:', '#{status}') == 'on'
            assert tm('show-option', '-gqv', 'status') == 'on'
            wb = tm('display-message', '-p', '-t', 'b:0', '#{window_id}')
            action('toggle-status', f'W:{wb}:{sb}')
            assert tm('display-message', '-p', '-t', 'b:', '#{status}') == 'off'
            assert tm('display-message', '-p', '-t', 'a:', '#{status}') == 'off'
            action('toggle-status', f'S:{sa}')
            assert tm('display-message', '-p', '-t', 'a:', '#{status}') == 'on'
            print('ok - toggle-status changes only the target session\'s status line')

            # A dock parked by reap-empty keeps the requested width when no
            # max-width is configured; the default cap is 0, not 48.
            tm('new-session', '-d', '-s', 'park', '-x', '160', '-y', '44', 'sleep 600')
            content = tm('display-message', '-p', '-t', 'park:0', '#{pane_id}')
            dest = tm('new-window', '-d', '-t', 'park:', '-P', '-F', '#{pane_id}', 'sleep 600')
            dest_window = tm('display-message', '-p', '-t', dest, '#{window_id}')
            dock = tm('split-window', '-d', '-h', '-l', '60', '-t', content, '-P', '-F', '#{pane_id}', 'sleep 600')
            tm('set-option', '-p', '-t', dock, '@tmux_canopy', '1')
            tm('set-option', '-p', '-t', dock, '@tmux_canopy_position', 'left')
            tm('set-option', '-g', '@tmux-canopy-width', '60')
            master, slave = pty.openpty()
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 44, 160, 0, 0))
            client = os.ttyname(slave)
            process = sp.Popen([executable, '-L', socket, 'attach-session', '-t', 'park'],
                               stdin=slave, stdout=slave, stderr=slave, env=env, start_new_session=True)
            os.close(slave)

            output = bytearray()

            def drain():
                try:
                    while chunk := os.read(master, 65536):
                        output.extend(chunk)
                except OSError:
                    pass
            threading.Thread(target=drain, daemon=True).start()
            wait(lambda: client in tm('list-clients', '-F', '#{client_tty}'), 'park client attach')
            tm('set-option', '-p', '-t', dock, '@tmux_canopy_client', client)
            tm('kill-pane', '-t', content)
            result = sp.run([str(ROOT / 'scripts/reap-empty')], env=script_env,
                            capture_output=True, text=True, timeout=30)
            assert result.returncode == 0, result.stderr
            wait(lambda: tm('display-message', '-p', '-t', dock, '#{window_id}') == dest_window,
                 'dock parked in the surviving window')
            assert tm('display-message', '-p', '-t', dock, '#{pane_width}') == '60', \
                tm('display-message', '-p', '-t', dock, '#{pane_width}')
            print('ok - a parked dock keeps the requested width with no max-width cap')

            # While a transition is published, the transitioning client's focus
            # hooks start no refresh shell; the settled refresh owns the update.
            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=20)
            extra = tm('split-window', '-d', '-t', dest, '-P', '-F', '#{pane_id}', 'sleep 600')
            tm('select-pane', '-t', dest)
            time.sleep(.3)
            target0 = tm('display-message', '-p', '-t', dock, '#{@tmux_canopy_target}')
            tm('set-option', '-g', '@tmux_canopy_transitioning_client', client)
            tm('set-option', '-g', '@tmux_canopy_transitioning_deadline', str(int(time.time()) + 5))
            tm('select-pane', '-t', extra)
            time.sleep(.4)
            assert tm('display-message', '-p', '-t', dock, '#{@tmux_canopy_target}') == target0, \
                'a gated focus hook must not refresh during a transition'
            tm('set-option', '-gu', '@tmux_canopy_transitioning_client')
            tm('set-option', '-gu', '@tmux_canopy_transitioning_deadline')
            tm('select-pane', '-t', dest)
            time.sleep(.2)
            tm('select-pane', '-t', extra)
            wait(lambda: tm('display-message', '-p', '-t', dock, '#{@tmux_canopy_target}') == extra,
                 'focus refresh resumes after the transition clears')
            print('ok - focus hooks start no refresh shell during a published transition')

            # A resize burst claims one worker inside tmux: intermediate columns
            # start no shell, the preference settles on the final width, and the
            # claims release afterwards.
            tm('set-option', '-g', '@tmux-canopy-transition', 'slot')
            tm('set-option', '-g', '@tmux-canopy-resize-mode', 'live')
            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=20)
            wait(lambda: tm('show-option', '-pqv', '-t', dock, '@tmux_canopy_sync_pending') == '',
                 'any earlier resize worker settled')
            for w in (44, 46, 48, 50, 52):
                tm('resize-pane', '-t', dock, '-x', str(w))
                time.sleep(.03)
            wait(lambda: tm('show-option', '-gqv', '@tmux_canopy_runtime_width') == '52',
                 'burst settles on the final width')
            wait(lambda: tm('show-option', '-pqv', '-t', dock, '@tmux_canopy_sync_pending') == '',
                 'sync claim released')
            wait(lambda: tm('show-option', '-pqv', '-t', dock, '@tmux_canopy_edge_pending') == '',
                 'edge claim released')
            assert tm('display-message', '-p', '-t', dock, '#{pane_width}') == '52'
            print('ok - a resize burst runs one claim-gated worker and settles on the final width')
            # Deliver the last column after the worker sampled a stable
            # width, while its claim still gates the after-resize hook.
            wrapper = Path(directory) / 'tmux'
            wrapper.write_text("""#!/bin/bash
if [[ $1 == display-message && $* == *'#{pane_width}|#{@tmux_canopy_sync_pending}'* ]]; then
    snapshot=$("$REAL_TMUX" "$@") || exit 1
    if [[ -e "$SAMPLED" ]]; then
        "$REAL_TMUX" resize-pane -t "$DOCK" -x 54 || exit 1
    else
        touch "$SAMPLED"
    fi
    printf '%s\\n' "$snapshot"
    exit
fi
exec "$REAL_TMUX" "$@"
""")
            wrapper.chmod(0o755)
            tm('set', '-p', '-t', dock, '@tmux_canopy_sync_pending', '12345')
            tm('set', '-p', '-t', dock, '@tmux_canopy_sync_deadline', str(int(time.time()) + 30))
            sp.run([str(ROOT / 'scripts/sync-width'), dock], check=True, timeout=10,
                   env=script_env | {'PATH': directory + ':' + env['PATH'], 'DOCK': dock,
                                     'REAL_TMUX': executable, 'SAMPLED': str(Path(directory) / 'sampled')})
            assert tm('show-option', '-gqv', '@tmux_canopy_runtime_width') == '54'
            assert not tm('show-option', '-pqv', '-t', dock, '@tmux_canopy_sync_pending')
            print('ok - resize between the last sample and release is committed')

            marker = Path(directory) / 'launch result'
            tm('set', '-g', '@tmux-canopy-launcher-3', f"Test|pwd | cat > '{marker}'; sleep 30")
            script_env.update(TMUX_PANE=dock, TMUX_CANOPY_CLIENT=client)
            menu = sp.Popen([str(ROOT / 'scripts/tree-action'), 'actions', 'P:' + dest], env=script_env)
            wait(lambda: b'Quick' in output, 'pane action menu')
            os.write(master, b'Q')
            wait(lambda: b'Launch' in output, 'launcher menu')
            os.write(master, b'3')
            menu.wait(timeout=5)
            wait(lambda: marker.exists() and marker.stat().st_size, 'launcher command')
            assert marker.read_text().strip() == tm('display', '-p', '-t', dest, '#{pane_current_path}')
            print('ok - launcher menu runs a pipeline in the selected directory')
        finally:
            if master:
                os.close(master)
            if process:
                process.terminate()
            sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)


if __name__ == '__main__':
    main()