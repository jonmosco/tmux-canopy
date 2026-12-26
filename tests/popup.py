#!/usr/bin/env python3
"""Popup mode behavior: ephemeral display-popup, auto-detection, and state caching."""
import fcntl
import os
from pathlib import Path
import pty
import shlex
import shutil
import signal
import struct
import subprocess as sp
import tempfile
import termios
import threading
import time
from support import install_fzf_probe

ROOT = Path(__file__).resolve().parents[1]


def main():
    executable = shutil.which('tmux')
    socket = f'canopy-popup-test-{os.getpid()}'
    env = {k: v for k, v in os.environ.items() if k not in ('TMUX', 'TMUX_PANE')}
    env['TERM'] = 'xterm-256color'
    master = process = None
    with tempfile.TemporaryDirectory(prefix='canopy-popup-test-', ignore_cleanup_errors=True) as directory:
        temp = Path(directory)
        started, selected = temp / 'started', temp / 'selected'

        def tm(*args):
            result = sp.run([executable, '-L', socket, *args], env=env, capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, (args, result.stderr)
            return result.stdout.strip()

        def wait(predicate, description):
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                if predicate():
                    return
                time.sleep(.04)
            raise AssertionError((description,
                                  tm('list-clients', '-F', '#{client_tty}|#{session_id}|#{pane_id}'),
                                  tm('list-panes', '-a', '-F', '#{session_id}|#{window_id}|#{pane_id}|#{pane_active}|#{@tmux_canopy}')))

        def display(pane, fmt):
            return tm('display-message', '-p', '-t', pane, fmt)

        def run(name, *args):
            result = sp.run([str(ROOT / 'scripts' / name), *args], env=script_env,
                            capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, (name, result.stderr)
            return result.stdout

        try:
            first = tm('-f', '/dev/null', 'new-session', '-d', '-s', 'test', '-x', '120', '-y', '30',
                       '-P', '-F', '#{pane_id}', 'sleep 600')
            second_pane = tm('new-window', '-d', '-t', 'test:', '-n', 'second', '-P', '-F', '#{pane_id}', 'sleep 600')
            tm('set-option', '-g', 'default-shell', '/bin/bash')
            tm('set-option', '-g', 'status', 'off')
            tm('set-option', '-g', '@tmux-canopy-mode', 'popup')

            script_env = env | {'TMUX': display(first, '#{socket_path},#{pid},0'), 'TMUX_PANE': first}
            install_fzf_probe(temp, [
                f'start:execute-silent(touch {started})',
                f'ctrl-x:execute-silent(printf "%s" {{3}} > {selected})'], script_env)

            master, slave = pty.openpty()
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 30, 120, 0, 0))
            client = os.ttyname(slave)
            process = sp.Popen([executable, '-L', socket, 'attach-session', '-t', 'test'], env=env,
                               stdin=slave, stdout=slave, stderr=slave, start_new_session=True)
            os.close(slave)

            def drain():
                try:
                    while os.read(master, 65536):
                        pass
                except OSError:
                    pass
            drainer = threading.Thread(target=drain, daemon=True)
            drainer.start()
            wait(lambda: client in tm('list-clients', '-F', '#{client_tty}'), 'attached client')
            script_env['TMUX_CANOPY_CLIENT'] = client
            tm('set-environment', '-g', 'PATH', script_env['PATH'])
            tm('set-environment', '-g', 'TMPDIR', str(temp))

            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=15)

            def toggle():
                cur = tm('display-message', '-c', client, '-p', '#{pane_id}')
                done = temp / f'toggle-{time.monotonic_ns()}'
                command = shlex.join([str(ROOT / 'scripts/toggle'), client, cur, '42', 'global', 'T', 'Tab', 'slot'])
                tm('run-shell', '-b', f'{command}; touch {shlex.quote(str(done))}')
                return done

            def ready_file_exists():
                return any(temp.glob('tmux-canopy.*.ready'))

            def open_popup(description):
                started.unlink(missing_ok=True)
                for old_ready in temp.glob('tmux-canopy.*.ready'):
                    old_ready.unlink(missing_ok=True)
                done = toggle()
                wait(lambda: started.exists() and is_popup_active() and ready_file_exists(), description)
                return done

            def wait_closed(done, description):
                # The sidebar clears its flag before tmux removes the overlay.
                # Wait for display-popup to return before opening another one.
                wait(lambda: done.exists() and not is_popup_active(), description)

            def probe_selection():
                selected.unlink(missing_ok=True)
                def poll():
                    if selected.exists() and selected.stat().st_size:
                        return True
                    os.write(master, b'\x18')
                    time.sleep(.08)
                    return False
                wait(poll, 'selection probe')
                return selected.read_text().strip()

            def is_popup_active():
                return any(line.startswith('@tmux_canopy_popup_') and line.endswith('1')
                           for line in tm('show-options', '-g').splitlines())

            # 1. Opening with mode=popup launches display-popup without splitting panes
            initial_panes = tm('list-panes', '-t', 'test:0', '-F', '#{pane_id}').splitlines()
            assert len(initial_panes) == 1, 'only one content pane initially'

            popup = open_popup('popup opened and active')
            panes_during_popup = tm('list-panes', '-t', 'test:0', '-F', '#{pane_id}').splitlines()
            assert len(panes_during_popup) == 1, 'no sidebar split pane created in popup mode'
            print('ok - popup mode opens via display-popup without altering window pane splits')

            # 2. Re-toggling while popup is active closes the popup
            toggle()
            wait_closed(popup, 'popup closed by re-toggle')
            print('ok - re-toggle closes active popup via display-popup -C')

            # 3. Pressing 'q' or 'Esc' inside popup closes it cleanly; 'Esc' during search leaves search open
            popup = open_popup('popup opened again')
            os.write(master, b'/test')
            wait(lambda: any(temp.glob('tmux-canopy.*.search')), 'popup search entered')
            os.write(master, b'\x1b')
            wait(lambda: not any(temp.glob('tmux-canopy.*.search')), 'Esc leaves popup search without closing')
            assert is_popup_active(), 'popup remains open after Esc clears search'
            time.sleep(.6)
            os.write(master, b'\x1b')
            wait_closed(popup, 'popup closed via Esc outside search')
            popup = open_popup('popup opened for q close')
            os.write(master, b'q')
            wait_closed(popup, 'popup closed via q')
            print('ok - pressing Esc leaves search then closes popup, and q exits cleanly')

            # 4. Collapsed branches survive reopening the popup.
            popup = open_popup('popup opened for fold cache')
            ready_stamp = max(path.stat().st_mtime_ns for path in temp.glob('tmux-canopy.*.ready'))
            os.write(master, b'h')

            def folded_state():
                for candidate in temp.glob('tmux-canopy.*'):
                    if candidate.name.startswith('tmux-canopy-popup-') or '.' in candidate.name[len('tmux-canopy.'):]:
                        continue
                    try:
                        lines = candidate.read_text().splitlines()
                    except OSError:
                        continue
                    if any(line.startswith(('S:', 'W:', 'DIR:')) for line in lines):
                        return True
                return False

            wait(folded_state, 'fold recorded before popup close')
            wait(lambda: any(path.stat().st_mtime_ns > ready_stamp
                             for path in temp.glob('tmux-canopy.*.ready')),
                 'fold reload painted before popup close')
            os.write(master, b'q')
            wait_closed(popup, 'popup closed after folding')

            def cached_fold():
                caches = list(temp.glob('tmux-canopy-popup-*'))
                try:
                    return bool(caches and any(line.startswith(('S:', 'W:', 'DIR:'))
                                               for line in caches[0].read_text().splitlines()))
                except OSError:
                    return False

            wait(cached_fold, 'popup fold cache')
            cache = next(temp.glob('tmux-canopy-popup-*'))
            assert cache.stat().st_mode & 0o777 == 0o600, oct(cache.stat().st_mode)
            print('ok - popup state cache preserves folds with private permissions')

            # 5. Switching to another window and reopening popup highlights the new window and pane
            session_id = tm('display-message', '-t', 'test:', '-p', '#{session_id}')
            tm('select-window', '-t', 'test:second')
            wait(lambda: tm('display-message', '-c', client, '-p', '#{window_name}') == 'second', 'client switched to second window')
            popup = open_popup('popup opened on second window')
            # quiet shows a single-pane window as one row with the window's identity.
            second_window = display(second_pane, '#{window_id}')
            wait(lambda: probe_selection() in (f'P:{second_pane}:{session_id}', f'W:{second_window}:{session_id}'),
                 'active second window highlighted')
            os.write(master, b'\r')
            wait_closed(popup, 'popup closed via Enter')
            assert tm('display-message', '-c', client, '-p', '#{window_name}') == 'second'
            print('ok - active window and pane are highlighted upon reopening popup')

            # 6. Switching to another pane in the same window and reopening popup highlights the new pane
            third_pane = tm('split-window', '-d', '-t', 'test:second', '-P', '-F', '#{pane_id}', 'sleep 600')
            tm('select-pane', '-t', third_pane)
            wait(lambda: tm('display-message', '-c', client, '-p', '#{pane_id}') == third_pane, 'client switched to split pane')
            popup = open_popup('popup opened on split pane')
            wait(lambda: probe_selection() == f'P:{third_pane}:{session_id}', 'active third split pane highlighted')
            os.write(master, b'q')
            wait_closed(popup, 'popup closed via q')
            print('ok - active split pane is highlighted upon reopening popup')

            # 7. Adaptive auto mode threshold
            tm('select-window', '-t', 'test:0')
            tm('set-option', '-g', '@tmux-canopy-mode', 'auto')
            tm('set-option', '-g', '@tmux-canopy-popup-threshold', '100')

            # Narrow terminal (80 cols < 100 threshold) -> opens as popup
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', 30, 80, 0, 0))
            os.kill(process.pid, signal.SIGWINCH)
            wait(lambda: display(first, '#{window_width}') == '80', 'terminal resized to 80')
            popup = open_popup('narrow window uses popup in auto mode')
            assert len(tm('list-panes', '-t', 'test:0', '-F', '#{pane_id}').splitlines()) == 1
            os.write(master, b'q')
            wait_closed(popup, 'narrow popup closed')
            print('ok - auto mode selects popup when terminal width is below threshold')

            # Wide terminal (120 cols >= 100 threshold) -> opens as sidebar split pane
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', 30, 120, 0, 0))
            os.kill(process.pid, signal.SIGWINCH)
            wait(lambda: display(first, '#{window_width}') == '120', 'terminal resized to 120')
            toggle()
            wait(lambda: len(tm('list-panes', '-t', 'test:0', '-F', '#{pane_id}').splitlines()) == 2, 'wide window opens split sidebar')
            assert not is_popup_active(), 'no popup in wide auto mode'
            print('ok - auto mode selects sidebar when terminal width meets threshold')

            # Close the sidebar pane
            toggle()
            wait(lambda: len(tm('list-panes', '-t', 'test:0', '-F', '#{pane_id}').splitlines()) == 1, 'sidebar closed')

            # 8. Invalid popup geometry falls back to the published defaults:
            # toggle validates raw settings with the same rules as plugin load.
            tm('set-option', '-g', '@tmux-canopy-mode', 'popup')
            tm('set-option', '-g', '@tmux-canopy-popup-width', 'bogus')
            tm('set-option', '-g', '@tmux-canopy-popup-height', 'bogus')
            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=15)
            assert tm('show-option', '-gqv', '@tmux_canopy_popup_width') == '85%'
            popup = open_popup('popup opened with normalized geometry')
            os.write(master, b'q')
            wait_closed(popup, 'normalized popup closed')
            print('ok - invalid popup geometry falls back to the normalized defaults')

        finally:
            if process:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except sp.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=3)
            sp.run([executable, '-L', socket, 'kill-server'], env=env, capture_output=True)
            if 'drainer' in locals():
                drainer.join(timeout=2)
            if master:
                try:
                    os.close(master)
                except OSError:
                    pass


if __name__ == '__main__':
    main()
