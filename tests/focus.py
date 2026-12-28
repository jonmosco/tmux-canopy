#!/usr/bin/env python3
"""Real-client active-location, pointer return, and debounce regressions."""
import fcntl
from support import highlighted_spans, install_fzf_probe
import os
from pathlib import Path
import pty
import shlex
import shutil
import struct
import subprocess as sp
import tempfile
import termios
import threading
import time

ROOT = Path(__file__).resolve().parents[1]


def main():
    socket = f'tree-focus-test-{os.getpid()}'
    executable = shutil.which('tmux')
    env = os.environ.copy()
    env.pop('TMUX', None)
    env.pop('TMUX_PANE', None)
    env['TERM'] = 'xterm-256color'
    processes, terminals = [], []
    with tempfile.TemporaryDirectory(prefix='tree-focus-', ignore_cleanup_errors=True) as directory:
        temp = Path(directory)
        selected, deliveries, state = (temp / name for name in ('selected', 'deliveries', 'state'))
        renders = temp / 'renders'
        deliveries.touch()
        renders.touch()
        state.touch()

        def tm(*args):
            p = sp.run([executable, '-L', socket, *args], env=env, text=True, capture_output=True, timeout=15)
            assert p.returncode == 0, (args, p.stderr)
            return p.stdout.strip()

        def run(script, *args):
            p = sp.run([str(ROOT / 'scripts' / script), *args], env=script_env, text=True,
                       capture_output=True, timeout=15)
            assert p.returncode == 0, (script, p.stderr)
            return p.stdout

        def display(pane, fmt):
            return tm('display-message', '-p', '-t', pane, fmt)

        def wait(predicate, message):
            until = time.monotonic() + 6
            while time.monotonic() < until:
                if predicate():
                    return
                time.sleep(.025)
            raise AssertionError((message, tm('list-clients', '-F', '#{client_tty}|#{session_id}|#{window_id}|#{pane_id}'), tm('list-panes', '-a', '-F', '#{pane_id}|#{pane_last}|#{@tmux_canopy}|#{@tmux_canopy_target}|#{@tmux_canopy_focus_location}|#{@tmux_canopy_focus_pending}')))

        def attach(session):
            master, slave = pty.openpty()
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 44, 160, 0, 0))
            tty = os.ttyname(slave)
            processes.append(sp.Popen([executable, '-L', socket, 'attach-session', '-t', session],
                                      stdin=slave, stdout=slave, stderr=slave, env=env, start_new_session=True))
            os.close(slave)
            terminals.append(master)

            def drain():
                try:
                    while os.read(master, 65536):
                        pass
                except OSError:
                    pass
            threading.Thread(target=drain, daemon=True).start()
            wait(lambda: tty in tm('list-clients', '-F', '#{client_tty}').splitlines(), 'client attach')
            return master, tty

        def location(sidebar):
            return tm('show-option', '-pqv', '-t', sidebar, '@tmux_canopy_focus_location')

        def active_rows():
            # The pane has the single green dot; its session and window are bold.
            return [line.split('\t')[0] for line in run('sidebar-source', '--stable').splitlines()
                    if '●' in line.split('\t')[1] or '▶' in line.split('\t')[1] or '\x1b[1m' in line.split('\t')[1]]

        def probe(sidebar):
            selected.unlink(missing_ok=True)
            def poll():
                if selected.exists() and selected.stat().st_size:
                    return True
                tm('send-keys', '-t', sidebar, 'M-z')
                time.sleep(.08)
                return False
            wait(poll, 'selection probe')
            return selected.read_text().strip()

        def pointer_line(sidebar):
            lines = tm('capture-pane', '-e', '-p', '-t', sidebar).splitlines()
            return next(i for i, line in enumerate(lines)
                        if any(highlighted_spans(line, include_background=False)))

        try:
            pane_a = tm('-f', '/dev/null', 'new-session', '-d', '-s', 'one', '-x', '160', '-y', '44', '-P', '-F', '#{pane_id}', 'sleep 600')
            peer = tm('split-window', '-d', '-h', '-t', pane_a, '-P', '-F', '#{pane_id}', 'sleep 600')
            pane_b = tm('new-window', '-d', '-t', 'one:', '-n', 'beta', '-P', '-F', '#{pane_id}', 'sleep 600')
            session = display(pane_a, '#{session_id}')
            wa, wb = (display(pane, '#{window_id}') for pane in (pane_a, pane_b))
            for index in range(16):
                last = tm('new-window', '-d', '-t', 'one:', '-n', f'extra-{index}', '-P', '-F', '#{pane_id}', 'sleep 600')
            pane_c = tm('new-session', '-d', '-s', 'two', '-x', '160', '-y', '44', '-P', '-F', '#{pane_id}', 'sleep 600')
            session_two = display(pane_c, '#{session_id}')
            tm('link-window', '-s', wb, '-t', 'two:5')
            tm('set-option', '-g', 'default-shell', '/bin/bash')
            tm('set-option', '-g', 'status', 'off')
            tm('set-option', '-g', 'mouse', 'on')
            tm('set-option', '-g', 'escape-time', '10')
            for option, value in [('scope', 'global'), ('transition', 'slot'), ('theme', 'ansi'),
                                  ('appearance', 'classic'), ('selection-style', 'reverse'),
                                  ('preview', 'off'), ('notifications', 'none')]:
                tm('set-option', '-g', '@tmux-canopy-' + option, value)
            script_env = env.copy()
            script_env.update(TMUX=display(pane_a, '#{socket_path},#{pid},0'), TMUX_PANE=pane_a,
                              TMUX_CANOPY_STATE=str(state))
            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=15)
            initial = [line.split('\t') for line in run('sidebar-source', '--stable').splitlines()]
            pos = next(i for i, row in enumerate(initial) if row[0] == 'P:' + last)
            bindings = [f'alt-a:pos({pos})', f"alt-z:execute-silent(printf '%s|%s|%s\\n' {{1}} {{3}} {{q}} > {selected})"]
            install_fzf_probe(temp, bindings, script_env)
            wrapper = temp / 'tmux'
            # Only the worker emits focus-committed. Requests can also name
            # focus_pending and send-keys, including conditional no-ops during
            # a burst. Count renders by tree-source's one batched snapshot.
            wrapper.write_text('#!/bin/bash\nif [[ "$1" == if-shell && "$*" == *focus-committed* ]]; then printf "%s\\n" "$6" >> ' + shlex.quote(str(deliveries)) + '; fi\n'
                               'if [[ "$*" == *list-sessions*list-windows*list-panes* ]]; then printf x >> ' + shlex.quote(str(renders)) + '; fi\n'
                               'exec ' + shlex.join([executable, '-L', socket]) + ' "$@"\n')
            wrapper.chmod(0o755)
            tm('set-environment', '-g', 'PATH', str(temp) + ':' + env['PATH'])
            # The sidebar inherits this PATH, so its renders pass the wrapper too.
            script_env['PATH'] = str(temp) + ':' + script_env['PATH']
            master, client = attach('one')
            script_env['TMUX_CANOPY_CLIENT'] = client
            run('toggle', client, pane_a, '42', 'global', 'T', 'Tab', 'slot')
            sidebar = next(row.split('|')[0] for row in tm('list-panes', '-a', '-F', '#{pane_id}|#{@tmux_canopy}').splitlines() if row.endswith('|1'))
            script_env['TMUX_PANE'] = sidebar
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'initial remembered content')
            jump_action = run('jump-current')
            assert 'reload-sync' in jump_action and 'clear-screen' not in jump_action, jump_action
            print('ok - focus pointer refresh does not clear the sidebar before reloading')
            # Exercise the real prefix binding, including an immediate return
            # before the debounced active-location marker necessarily catches up.
            def focus_key():
                os.write(master, b'\x02\x1bt')
            focus_key()
            wait(lambda: tm('display-message', '-p', '-c', client, '#{pane_id}') == pane_a, 'focus shortcut returns to content')
            tm('select-pane', '-t', peer)
            focus_key()
            wait(lambda: tm('display-message', '-p', '-c', client, '#{pane_id}') == sidebar, 'focus shortcut enters sidebar')
            focus_key()
            wait(lambda: tm('display-message', '-p', '-c', client, '#{pane_id}') == peer, 'focus shortcut returns to latest pane')
            tm('select-pane', '-t', pane_a)
            focus_key()
            wait(lambda: tm('display-message', '-p', '-c', client, '#{pane_id}') == sidebar, 'focus shortcut restores sidebar')
            print('ok - prefix focus shortcut toggles focus without closing the sidebar')
            time.sleep(.3)
            tm('send-keys', '-t', sidebar, 'M-a')
            before, row_before = probe(sidebar), pointer_line(sidebar)
            assert before.startswith('P:' + last + '|')

            # Actual client keystrokes retain client identity even with another
            # attached client. No global "most recent client" assumptions.
            tm('bind-key', '-n', 'F5', 'select-pane', '-t', pane_a)
            tm('bind-key', '-n', 'F6', 'select-pane', '-t', peer)
            tm('bind-key', '-n', 'F7', 'select-window', '-t', wb)
            tm('bind-key', '-n', 'F8', 'select-window', '-t', wa)
            tm('bind-key', '-n', 'F9', 'select-pane', '-t', sidebar)
            # Browse to a distant row, then leave the sidebar for the pane
            # already active beneath it. Leaving the sidebar still jumps the
            # pointer to that pane even though the active-location value has
            # not changed.
            os.write(master, b'\x1b[15~')
            wait(lambda: probe(sidebar).startswith('P:' + pane_a + '|'), 'same-pane departure selects active row')
            assert pointer_line(sidebar) != row_before
            time.sleep(.3)
            # Browse away again, then switch content panes without entering the
            # sidebar: ● and target move, the browse pointer stays put.
            tm('send-keys', '-t', sidebar, 'M-a')
            wait(lambda: probe(sidebar).startswith('P:' + last + '|'), 'browse away before pane switch')
            browsed = probe(sidebar)
            rendered = renders.stat().st_size
            os.write(master, b'\x1b[17~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'native pane focus marker')
            wait(lambda: display(sidebar, '#{@tmux_canopy_target}') == peer, 'native pane focus updates target')
            time.sleep(.3)
            assert probe(sidebar) == browsed, 'pane focus must not move the browse pointer'
            assert renders.stat().st_size - rendered == 1, renders.stat().st_size - rendered
            assert set(active_rows()) == {'S:' + session, f'W:{wa}:{session}', 'P:' + peer}
            print('ok - native pane focus updates ● without moving the browse pointer')

            # Real SGR mouse click focuses the other content pane; pointer stays.
            x, y = map(int, display(pane_a, '#{pane_left}|#{pane_top}').split('|'))
            os.write(master, f'\x1b[<0;{x+2};{y+2}M\x1b[<0;{x+2};{y+2}m'.encode())
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'mouse pane focus marker')
            wait(lambda: display(sidebar, '#{@tmux_canopy_target}') == pane_a, 'mouse pane focus updates target')
            assert probe(sidebar) == browsed, 'mouse pane focus must not move the browse pointer'
            # Entering the sidebar jumps to the live content row.
            time.sleep(.2)
            count = len(deliveries.read_text().splitlines())
            os.write(master, b'\x1b[20~')
            wait(lambda: probe(sidebar).startswith('P:' + pane_a + '|'), 'return selects current pane')
            assert location(sidebar) == f'{session}|{wa}|{pane_a}'
            assert len(deliveries.read_text().splitlines()) == count
            print('ok - mouse focus keeps browse selection; returning to sidebar selects the content pane')

            os.write(master, b'\x1b[17~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'prepare pane burst')
            time.sleep(.2)
            # Browse away first: the burst ends on pane_a, so a stray jump there
            # would otherwise be invisible.
            tm('send-keys', '-t', sidebar, 'M-a')
            wait(lambda: probe(sidebar).startswith('P:' + last + '|'), 'browse away before pane burst')
            browsed = probe(sidebar)
            # A repeated hook at the leading location is a no-op while a
            # worker holds the claim. It must not be logged as a worker commit.
            count = len(deliveries.read_text().splitlines())
            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy_focus_pending', '1.1.1')
            run('refresh-sidebar', peer, client, 'after-select-pane')
            assert len(deliveries.read_text().splitlines()) == count, deliveries.read_text().splitlines()[count:]
            assert probe(sidebar) == browsed
            tm('set-option', '-pu', '-t', sidebar, '@tmux_canopy_focus_pending')
            count = len(deliveries.read_text().splitlines())
            rendered = renders.stat().st_size
            os.write(master, (b'\x1b[15~\x1b[17~' * 4) + b'\x1b[15~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'rapid pane burst')
            time.sleep(.25)
            assert len(deliveries.read_text().splitlines()) == count + 1, deliveries.read_text().splitlines()[count:]
            # The first switch repaints at once and the settled target at most once more.
            assert 1 <= renders.stat().st_size - rendered <= 2, renders.stat().st_size - rendered
            assert probe(sidebar) == browsed, 'a pane burst must not move the browse pointer'
            print('ok - rapid real pane switches repaint at most twice, keep the browse pointer and end on the settled target')

            # Once the pointer is back on the live row, native pane and window
            # switches carry it along with ●. Browsing away stops following.
            tm('send-keys', '-t', sidebar, 'C-o')
            wait(lambda: probe(sidebar).startswith('P:' + pane_a + '|'), 'pointer returns to live row')
            os.write(master, b'\x1b[17~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'native pane focus before follow')
            wait(lambda: probe(sidebar).startswith('P:' + peer + '|'), 'pointer follows native pane switch')
            os.write(master, b'\x1b[15~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'native pane return before window follow')
            wait(lambda: probe(sidebar).startswith('P:' + pane_a + '|'), 'pointer follows native pane return')
            os.write(master, b'\x1b[18~')
            wait(lambda: location(sidebar) == f'{session}|{wb}|{pane_b}', 'native window focus before follow')
            wait(lambda: probe(sidebar).startswith('P:' + pane_b + '|'), 'pointer follows native window switch')
            os.write(master, b'\x1b[19~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'native window return before follow')
            wait(lambda: probe(sidebar).startswith('P:' + pane_a + '|'), 'pointer follows native window return')
            print('ok - native pane and window switches move a following pointer')
            tm('send-keys', '-t', sidebar, 'M-a')
            wait(lambda: probe(sidebar).startswith('P:' + last + '|'), 'browse away before window switch')
            browsed = probe(sidebar)
            os.write(master, b'\x1b[18~')
            wait(lambda: location(sidebar) == f'{session}|{wb}|{pane_b}', 'native window focus with browsed pointer')
            time.sleep(.3)
            assert probe(sidebar) == browsed, 'window focus must keep a browsed pointer'
            os.write(master, b'\x1b[19~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{pane_a}', 'native window return with browsed pointer')
            time.sleep(.2)
            assert probe(sidebar) == browsed, 'window focus must keep a browsed pointer'
            print('ok - native window switches keep a deliberately browsed pointer')

            # Collapse the active window in the *actual* UI state file.
            # Use the existing window row and h, not a filesystem side channel.
            tm('send-keys', '-t', sidebar, 'Home')
            # A search selects the window by name; clear it after collapse.
            tm('rename-window', '-t', wa, 'focus-collapse')
            time.sleep(.2)
            # Rename refresh is asynchronous; wait for search mode to be
            # visibly entered rather than typing across an in-flight reload.
            def enter_search():
                tm('send-keys', '-t', sidebar, '/')
                time.sleep(.08)
                return tm('capture-pane', '-p', '-t', sidebar).startswith('search ›')
            wait(enter_search, 'search mode after rename refresh')
            tm('send-keys', '-t', sidebar, '-l', 'focus-collapse')
            time.sleep(.15)
            filtered = probe(sidebar)
            assert filtered.split('|')[2] == 'focus-collapse', filtered
            filtered_before = probe(sidebar)
            os.write(master, b'\x1b[17~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'filtered focus refresh')
            wait(lambda: display(sidebar, '#{@tmux_canopy_target}') == peer, 'filtered focus updates target')
            assert probe(sidebar) == filtered_before, 'pane focus must keep a filtered browse selection'
            print('ok - pane focus keeps a filtered browse selection while updating ●')
            wait(enter_search, 'search mode before collapsing active window')
            tm('send-keys', '-t', sidebar, '-l', 'focus-collapse')
            time.sleep(.15)
            assert probe(sidebar).split('|')[2] == 'focus-collapse'
            tm('send-keys', '-t', sidebar, 'Escape')
            time.sleep(.3)
            tm('send-keys', '-t', sidebar, 'h')
            time.sleep(.15)
            os.write(master, b'\x1b[18~')
            wait(lambda: location(sidebar) == f'{session}|{wb}|{pane_b}', 'native window focus marker')
            os.write(master, b'\x1b[19~')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'return to collapsed window')
            capture = tm('capture-pane', '-p', '-t', sidebar)
            assert '▸ 0:focus-collapse' in capture, capture
            print('ok - window switches update markers without expanding collapsed branches')

            # Coalesce concurrent duplicate/stale requests and ignore a stale
            # hook pane. Only one delivery is needed for the final target.
            tm('set-option', '-pu', '-t', sidebar, '@tmux_canopy_focus_location')
            time.sleep(.2)
            count = len(deliveries.read_text().splitlines())
            jobs = [sp.Popen([str(ROOT / 'scripts/refresh-sidebar'), '%999999', client], env=script_env) for _ in range(12)]
            for job in jobs:
                assert job.wait(timeout=10) == 0
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'coalesced stale requests')
            time.sleep(.2)
            assert len(deliveries.read_text().splitlines()) == count + 1
            count = len(deliveries.read_text().splitlines())
            for _ in range(3):
                run('refresh-sidebar', '%999999', client)
            time.sleep(.2)
            assert len(deliveries.read_text().splitlines()) == count
            print('ok - stale requests coalesce and unchanged locations do not reload')

            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy_focus_pending', '1.1.1')
            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy_focus_deadline', '1')
            tm('set-option', '-pu', '-t', sidebar, '@tmux_canopy_focus_location')
            run('refresh-sidebar', peer, client)
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'expired focus worker recovery')
            assert display(sidebar, '#{@tmux_canopy_focus_pending}') == ''
            print('ok - an expired focus-worker claim recovers automatically')

            # A linked pane must mark only the session occurrence the client uses.
            tm('bind-key', '-n', 'F9', 'switch-client', '-t', f'{session_two}:{wb}')
            os.write(master, b'\x1b[20~')
            wait(lambda: location(sidebar) == f'{session_two}|{wb}|{pane_b}', 'linked session focus')
            assert f'W:{wb}:{session_two}' in active_rows()
            assert f'W:{wb}:{session}' not in active_rows()
            # Restore the first client's session before attaching a guest.
            tm('switch-client', '-c', client, '-t', f'{session}:{wa}')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'restore first owner')
            tm('bind-key', '-n', 'F10', 'new-window', '-n', 'fresh', 'sleep 600')
            os.write(master, b'\x1b[21~')
            def first_client_location():
                return next(row.split('|', 1)[1] for row in tm('list-clients', '-F', '#{client_tty}|#{session_id}|#{window_id}|#{pane_id}').splitlines() if row.startswith(client + '|'))
            wait(lambda: first_client_location().split('|')[1] != wa, 'native new-window command')
            wait(lambda: location(sidebar) == first_client_location(), 'new-window marker')
            tm('switch-client', '-c', client, '-t', f'{session}:{wa}')
            wait(lambda: location(sidebar) == f'{session}|{wa}|{peer}', 'restore after new window')
            print('ok - newly created windows receive the active marker')

            _second_master, second_client = attach('two')
            tm('select-window', '-t', display(pane_c, '#{window_id}'))
            run('toggle', second_client, pane_c, '42', 'global', 'T', 'Tab', 'slot')
            assert not any(row.endswith('|' + second_client) for row in tm(
                'list-panes', '-a', '-F', '#{pane_id}|#{@tmux_canopy_client}').splitlines())
            before = location(sidebar)
            count = deliveries.stat().st_size
            run('refresh-sidebar', pane_c, second_client)
            time.sleep(.2)
            assert location(sidebar) == before and deliveries.stat().st_size == count
            os.write(master, b'\x1b[18~')
            wait(lambda: location(sidebar) == f'{session}|{wb}|{pane_b}', 'first owner window switch')
            time.sleep(.2)
            print('ok - linked-session markers and refresh delivery are owner-specific')
        finally:
            sp.run([executable, '-L', socket, 'kill-server'], env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)
            for process in processes:
                process.wait(timeout=5)
            for fd in terminals:
                os.close(fd)
    print('all active-location tests passed')


if __name__ == '__main__':
    main()
