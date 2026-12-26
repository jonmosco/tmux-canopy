#!/usr/bin/env python3
"""Read-only captures, real fzf clipping/toggling, and the native popup."""
import fcntl
from support import install_fzf_probe
import os
from pathlib import Path
import pty
import re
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
    socket = f'tree-preview-test-{os.getpid()}'
    executable = shutil.which('tmux')
    env = os.environ.copy()
    for name in ('TMUX', 'TMUX_PANE', 'FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'TMUX_CANOPY_PREVIEW_EXPANDED'):
        env.pop(name, None)
    env['TERM'] = 'xterm-256color'
    master = None
    client_process = None
    with tempfile.TemporaryDirectory(prefix='tree-preview-', ignore_cleanup_errors=True) as directory:
        temp = Path(directory)
        signals, selected, state = (temp / name for name in ('signals', 'selected', 'state'))
        for path in (signals, state):
            path.touch()

        def tm(*args):
            result = sp.run([executable, '-L', socket, *args], env=env, text=True, capture_output=True, timeout=10)
            assert result.returncode == 0, (args, result.stderr)
            return result.stdout.rstrip('\n')

        def display(pane, fmt):
            return tm('display-message', '-p', '-t', pane, fmt)

        def wait(predicate, message):
            end = time.monotonic() + 8
            while time.monotonic() < end:
                if predicate():
                    return
                time.sleep(.04)
            raise AssertionError(message)

        def run(script, *args, extra=None):
            result = sp.run([str(ROOT / 'scripts' / script), *args], env=script_env | (extra or {}),
                            text=True, capture_output=True, timeout=15)
            assert result.returncode == 0, (script, result.stderr)
            return result.stdout

        def capture():
            return tm('capture-pane', '-p', '-t', sidebar)

        def preview_border():
            lines = capture().splitlines()
            for index, line in enumerate(lines):
                match = re.fullmatch(r'\s*┌─* (.+?) ─+┐\s*', line)
                if match:
                    bottom = next((row for row in range(index + 1, len(lines))
                                   if re.fullmatch(r'\s*└─+┘\s*', lines[row])), None)
                    if bottom is not None:
                        assert all(re.fullmatch(r'\s*│.*│\s*', row)
                                   for row in lines[index + 1:bottom]), lines[index:bottom + 1]
                        return index, match.group(1), bottom
            return None

        def probe():
            selected.unlink(missing_ok=True)
            tm('send-keys', '-t', sidebar, 'M-z')
            wait(lambda: selected.exists() and selected.stat().st_size, 'selection probe')
            return selected.read_text()

        def descendants():
            rows = [line.split(None, 2) for line in sp.check_output(['ps', '-eo', 'pid=,ppid=,comm='], text=True).splitlines()]
            pids = {server_pid}
            for _ in range(12):
                pids.update(int(pid) for pid, parent, _ in rows if int(parent) in pids)
            return {(int(pid), Path(command).name) for pid, _, command in rows if int(pid) in pids}

        fixture = temp / 'terminal.py'
        fixture.write_text('''import os, signal, sys, tty
signal.signal(signal.SIGWINCH, lambda *_: open(sys.argv[1], 'a').write('resize\\n'))
tty.setraw(0)
def draw(key):
    width, height = os.get_terminal_size()
    if key == b't':
        out = '\\033[?1049h\\033[2J'
        for row in range(height):
            text = 'TUI%02d | columns aligned | ' % row
            out += '\\033[%d;1H' % (row + 1) + text.ljust(width - 10, '-') + 'RIGHTEND'
        out += '\\033[%d;1H' % (height // 2)
    else:
        out = '\\033[?1049l\\033[2J\\033[H'
        for row in range(80):
            text = 'ROW%03d 界🙂 | ' % row
            out += '\\033[31m' + text.ljust(width - 15, '-') + 'RIGHTEND\\033[0m\\r\\n'
        out += 'DONE'
    os.write(1, out.encode())
draw(b'n')
while True:
    key = os.read(0, 1)
    if key in (b'n', b't'): draw(key)
''')
        # The path-abbreviation checks below set HOME to the parent of the
        # pane's directory, so give the pane one of our own. Inheriting the
        # checkout directory made the suite depend on how deep that is: a
        # repository at the root of a filesystem left HOME as /, which
        # scripts/path-lib.sh declines to abbreviate.
        workspace = Path(directory) / 'home' / 'workspace'
        workspace.mkdir(parents=True)
        try:
            pane = tm('-f', '/dev/null', 'new-session', '-d', '-s', 'preview', '-x', '160', '-y', '44',
                      '-c', str(workspace),
                      '-P', '-F', '#{pane_id}', shlex.join(['python3', str(fixture), str(signals)]))
            server_pid = int(display(pane, '#{pid}'))
            tm('set-option', '-g', 'status', 'off')
            tm('set-option', '-g', 'default-shell', '/bin/bash')
            for option, value in [('scope', 'global'), ('transition', 'slot'), ('theme', 'mono'),
                                  ('appearance', 'classic'), ('preview', 'off')]:
                tm('set-option', '-g', '@tmux-canopy-' + option, value)
            script_env = env | {'TMUX': display(pane, '#{socket_path},#{pid},0'), 'TMUX_PANE': pane,
                                'TMUX_CANOPY_STATE': str(state), 'FZF_PREVIEW_LINES': '12', 'FZF_PREVIEW_COLUMNS': '40'}
            overflow = temp / 'overflow.sh'
            overflow.write_text('#!/bin/sh\n'
                                'printf "%*s\\n" "$((FZF_PREVIEW_COLUMNS - 1))" agent-heading-right-edge\n'
                                'i=0\nwhile [ "$i" -lt 80 ]; do\n'
                                '  printf "output row %s\\n" "$i"\n  i=$((i + 1))\ndone\n')
            overflow.chmod(0o755)
            bindings = ['alt-t:pos(3)', 'alt-w:pos(2)',
                        f"alt-z:execute-silent(printf '%s|%s\\n' {{1}} {{q}} > {selected})",
                        f"alt-v:change-preview({shlex.quote(str(overflow))})+refresh-preview",
                        f"alt-r:change-preview({shlex.quote(str(ROOT / 'scripts/sidebar-preview'))} {{1}})+refresh-preview"]
            install_fzf_probe(temp, bindings, script_env)
            master, slave = pty.openpty()
            fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 44, 160, 0, 0))
            client = os.ttyname(slave)
            client_process = sp.Popen([executable, '-L', socket, 'attach-session', '-t', 'preview'],
                                     stdin=slave, stdout=slave, stderr=slave, env=env, start_new_session=True)
            os.close(slave)

            terminal_output = bytearray()
            def drain():
                try:
                    while data := os.read(master, 65536):
                        terminal_output.extend(data)
                        if len(terminal_output) > 2_000_000:
                            del terminal_output[:1_000_000]
                except OSError:
                    pass
            threading.Thread(target=drain, daemon=True).start()
            wait(lambda: client in tm('list-clients', '-F', '#{client_tty}'), 'client attach')
            script_env['TMUX_CANOPY_CLIENT'] = client
            tm('set-option', '-g', '@tmux-canopy-agents', 'on')
            run('toggle', client, pane, '42', 'global', 'T', 'Tab', 'slot')
            sidebar = next(row.split('|')[0] for row in tm('list-panes', '-a', '-F', '#{pane_id}|#{@tmux_canopy}').splitlines() if row.endswith('|1'))
            script_env['TMUX_PANE'] = sidebar
            wait(lambda: any(command == 'fzf' for _, command in descendants()), 'fzf running')
            time.sleep(.2)
            tm('send-keys', '-t', pane, '-l', 'n')
            wait(lambda: 'DONE' in tm('capture-pane', '-p', '-t', pane), 'normal screen drawn')
            time.sleep(.1)
            geometry = display(pane, '#{pane_width}|#{pane_height}')
            signal_count = signals.read_text()
            fzf_pids = {pid for pid, command in descendants() if command == 'fzf'}
            normal = run('sidebar-preview', 'P:' + pane)
            assert len(normal.splitlines()) <= 12 and 'ROW079' in normal and 'DONE' in normal
            assert '[recent crop]' in normal and '\x1b[' in normal and '界🙂' in normal
            for rows in ('1', '2', '3', '6'):
                assert len(run('sidebar-preview', 'P:' + pane, extra={'FZF_PREVIEW_LINES': rows}).splitlines()) <= int(rows)
            for token in ('Q:' + pane, f'X:{server_pid}:{pane}'):
                assert len(run('sidebar-preview', token).splitlines()) <= 12
            assert 'no longer available' in run('sidebar-preview', 'P:%999999')
            print('ok - compact row budgets, latest shell output, color/Unicode, and missing panes')
            tm('set-option', '-g', '@tmux_canopy_notifications', 'all')
            for provider in ('activity', 'bell', 'silence'):
                tm('set-option', '-p', '-t', pane, '@tmux_canopy_notice_pane_' + provider, '1')
            for rows in ('1', '2', '3', '6', '12'):
                flagged = run('sidebar-preview', 'P:' + pane, extra={'FZF_PREVIEW_LINES': rows})
                assert flagged.startswith('Unread: activity, bell, silence\n'), flagged
                assert len(flagged.splitlines()) <= int(rows)
            window = display(pane, '#{window_id}')
            session = display(pane, '#{session_id}')
            for provider in ('activity', 'bell', 'silence'):
                tm('set-option', '-w', '-t', window, '@tmux_canopy_notice_' + provider, '1')
            for token in ('W:' + window, 'S:' + session):
                assert 'unread: activity bell silence' in run('sidebar-preview', token)
            tm('set-option', '-g', '@tmux_canopy_notifications', 'none')
            for token in ('P:' + pane, 'W:' + window, 'S:' + session):
                assert 'unread:' not in run('sidebar-preview', token).lower()
            tm('set-option', '-g', '@tmux_canopy_notifications', 'all')
            for provider in ('activity', 'bell', 'silence'):
                tm('set-option', '-wu', '-t', window, '@tmux_canopy_notice_' + provider)
                tm('set-option', '-pu', '-t', pane, '@tmux_canopy_notice_pane_' + provider)
            print('ok - preview lists all notification types without exceeding its row budget')
            # Directories under HOME read as ~/..., leaving room for the rest.
            where = Path(display(pane, '#{pane_current_path}'))
            # Guard the decoupling above: a shallow path would silently make
            # HOME / and turn the abbreviation checks into no-ops. Compare both
            # resolved, since tmux reports the pane's directory resolved and on
            # macOS /var is a symlink to /private/var. The checks below use what
            # tmux reported, which is also what the preview script is given.
            assert where.resolve() == workspace.resolve(), (where, workspace)
            window_rows = run('sidebar-preview', f'W:{window}:{session}', extra={'HOME': str(where.parent)})
            assert f'  ~/{where.name}' in window_rows and str(where) not in window_rows, window_rows
            assert 'ROW079' in window_rows and 'DONE' in window_rows and '\x1b[' in window_rows, window_rows
            assert len(window_rows.splitlines()) <= 12
            session_rows = run('sidebar-preview', 'S:' + session)
            assert 'Session: preview' in session_rows and f'Pane: {pane}' in session_rows, session_rows
            assert 'ROW079' in session_rows and 'DONE' in session_rows and '\x1b[' in session_rows, session_rows
            assert len(session_rows.splitlines()) <= 12
            for rows in ('1', '2', '3', '6'):
                for token in ('W:' + window, f'W:{window}:{session}', 'S:' + session):
                    assert len(run('sidebar-preview', token, extra={'FZF_PREVIEW_LINES': rows}).splitlines()) <= int(rows)
            pane_rows = run('sidebar-preview', 'P:' + pane, extra={'HOME': str(where.parent)}).splitlines()
            assert pane_rows[1] == f'~/{where.name}', pane_rows[:2]
            assert run('sidebar-preview', 'P:' + pane, extra={'HOME': str(where)}).splitlines()[1] == '~'
            assert run('sidebar-preview', 'W:' + window, extra={'HOME': '/elsewhere'}).splitlines()[2].endswith(str(where))
            print('ok - previews show directories under HOME as ~ and include live captures on window/session rows')


            tm('send-keys', '-t', sidebar, 'M-t')
            before = probe()
            assert before.startswith('P:' + pane + '|')
            assert preview_border() is None
            tm('send-keys', '-t', sidebar, 'p')
            wait(lambda: 'ROW079' in capture(), 'drawer shown')
            assert 'RIGHTEND' not in capture(), capture()
            assert '界🙂' in capture()
            terminal_border = preview_border()
            assert terminal_border is not None and 'DONE' in capture()
            tm('send-keys', '-t', sidebar, 'M-w')
            wait(lambda: 'Window: preview' in capture() and 'DONE' in capture(), 'window preview with capture')
            assert preview_border() == terminal_border
            tm('send-keys', '-t', sidebar, 'M-t')
            wait(lambda: 'ROW079' in capture(), 'pane preview restored')
            for _ in range(2):
                tm('send-keys', '-t', sidebar, 'p')
                wait(lambda: preview_border() is None, 'drawer hidden')
                tm('send-keys', '-t', sidebar, 'p')
                wait(lambda: 'ROW079' in capture(), 'drawer reshown')
            assert probe() == before
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: preview_border() is not None and preview_border()[1] != terminal_border[1]
                 and 'ROW079' not in capture() and 'DONE' not in capture(), 'structured inspector shown')
            inspector_border = preview_border()
            assert inspector_border is not None and inspector_border[::2] == terminal_border[::2]
            assert inspector_border[1] != terminal_border[1], 'inspector has the same visible mode label as terminal preview'
            assert 'ROW079' not in capture() and 'DONE' not in capture()
            assert probe() == before
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: preview_border() is not None and preview_border()[1] not in (terminal_border[1], inspector_border[1])
                 and 'ROW079' not in capture() and 'DONE' not in capture(), 'agent list drawer shown')
            list_border = preview_border()
            assert list_border is not None and list_border[::2] == terminal_border[::2]
            assert 'Agent list' in list_border[1], list_border
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: 'ROW079' in capture() and 'DONE' in capture() and preview_border() == terminal_border,
                 'terminal drawer and mode label restored')
            assert probe() == before
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: preview_border() == inspector_border and 'ROW079' not in capture() and 'DONE' not in capture(),
                 'inspector label and content restored')
            tm('send-keys', '-t', sidebar, 'A')
            wait(lambda: preview_border() == terminal_border and 'ROW079' in capture() and 'DONE' in capture(),
                 'agent mode off uses terminal preview and its label')
            tm('send-keys', '-t', sidebar, 'A')
            wait(lambda: preview_border() == inspector_border and 'ROW079' not in capture() and 'DONE' not in capture(),
                 'agent mode on restores inspector choice and its label')
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: preview_border() == list_border and 'ROW079' not in capture() and 'DONE' not in capture(),
                 'agent list mode reached on second i')
            tm('send-keys', '-t', sidebar, 'i')
            wait(lambda: preview_border() == terminal_border and 'ROW079' in capture() and 'DONE' in capture(),
                 'terminal mode restored before remaining preview checks')
            assert probe() == before
            print('ok - real fzf clips wide rows, keeps drawer height steady, and toggles with p and i')

            tm('send-keys', '-t', sidebar, 'M-v')
            wait(lambda: 'output row 0' in capture(), 'overflowing preview shown')
            overflow_screen = capture()
            assert 'agent-heading-right-edge' in overflow_screen, overflow_screen
            assert any(re.search(r'│\s*│\s*$', line) for line in overflow_screen.splitlines()), \
                'overflowing preview lost its scrollbar'
            tm('send-keys', '-t', sidebar, 'M-r')
            wait(lambda: 'ROW079' in capture() and 'output row 0' not in capture(), 'normal preview restored')
            assert probe() == before
            print('ok - an overflowing preview keeps its right-aligned heading unobscured and its scrollbar visible')

            tm('send-keys', '-t', pane, '-l', 't')
            wait(lambda: display(pane, '#{alternate_on}') == '1', 'alternate screen')
            tui = run('sidebar-preview', 'P:' + pane)
            assert '[screen crop]' in tui and 'TUI' in tui and 'ROW' not in tui
            assert len(tui.splitlines()) <= 12
            expanded = run('sidebar-preview', 'P:' + pane, extra={'TMUX_CANOPY_PREVIEW_EXPANDED': '1'})
            assert 'TUI00' in expanded and f'TUI{int(geometry.split("|")[1]) - 1:02d}' in expanded
            assert 'ROW' not in expanded
            print('ok - TUI captures use only the active screen; enlarged snapshots include all screen rows')

            tm('send-keys', '-t', sidebar, 'P')
            wait(lambda: any(command == 'less' for _, command in descendants()), 'enlarged native popup')
            os.write(master, b'q')
            wait(lambda: not any(command == 'less' for _, command in descendants()), 'popup closed')
            time.sleep(.15)
            assert probe() == before
            # A hostile buffer name must remain data, including in the popup,
            # for both legacy B: tokens and current B2: hex-encoded tokens.
            sentinel = temp / 'must-not-exist'
            name = "odd'$(touch " + str(sentinel) + ")"
            tm('set-buffer', '-b', name, 'safe buffer content')
            b2_token = 'B2:' + name.encode().hex()
            for buf_token in ('B:' + name, b2_token, 'DIR:' + pane):
                popup = sp.Popen([str(ROOT / 'scripts/preview-popup'), buf_token], env=script_env,
                                 stdout=sp.DEVNULL, stderr=sp.PIPE)
                wait(lambda: any(command == 'less' for _, command in descendants()), f'popup for {buf_token}')
                os.write(master, b'q')
                popup.communicate(timeout=10)
                assert popup.returncode == 0 and not sentinel.exists()
            assert run('sidebar-preview', 'DIR:' + pane) == run('sidebar-preview', 'P:' + pane)
            assert display(pane, '#{pane_width}|#{pane_height}') == geometry
            assert signals.read_text() == signal_count
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            print('ok - Shift-p popup, safe buffer names, selection/fzf identity, and zero application SIGWINCH')

            # Help is an overlay: the sidebar must keep its current display
            # throughout, rather than handing its terminal over to the helper.
            dock_geometry = display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}')
            sidebar_screen = capture()
            terminal_output.clear()
            tm('send-keys', '-t', sidebar, '?')
            wait(lambda: b'SIDEBAR HELP' in terminal_output, 'help popup opens')
            assert capture() == sidebar_screen, 'Help replaced the sidebar display'
            assert display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}') == dock_geometry
            assert display(pane, '#{pane_width}|#{pane_height}') == geometry
            terminal_output.clear()
            os.write(master, b'G')
            wait(lambda: b'Retained' in terminal_output, 'help scrolls to the last section')
            os.write(master, b'q')
            assert probe() == before
            assert capture() == sidebar_screen, 'Help changed the sidebar display on exit'
            assert display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}') == dock_geometry
            assert signals.read_text() == signal_count
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            print('ok - readable scrollable Help preserves selection, fzf, pane sizes and application SIGWINCH count')

            terminal_output.clear()
            tm('send-keys', '-t', sidebar, 'g')
            wait(lambda: b'SIDEBAR LEGEND' in terminal_output, 'legend popup opens')
            assert capture() == sidebar_screen, 'Legend replaced the sidebar display'
            assert display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}') == dock_geometry
            os.write(master, b'q')
            assert probe() == before
            assert capture() == sidebar_screen, 'Legend changed the sidebar display on exit'
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            print('ok - Legend opens with g and preserves the sidebar and pane geometry')

            # Exercise the actual prefix binding with the same persistent fzf.
            for _ in range(3):
                tm('split-window', '-d', '-v', '-l', '6', '-t', pane, 'sleep 600')
            sp.run([str(ROOT / 'tmux-canopy.tmux')], env=script_env, check=True, timeout=15)
            tm('set-option', '-g', 'prefix', 'C-a')
            dock_geometry = display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}')
            seen = set()
            for index in range(7):
                os.write(master, b'\x01 ')
                wait(lambda: display(pane, '#{@tmux_canopy_content_layout}') not in seen, 'Ctrl-a Space changes content layout')
                seen.add(display(pane, '#{@tmux_canopy_content_layout}'))
                assert display(sidebar, '#{pane_left}|#{pane_top}|#{pane_width}|#{pane_height}') == dock_geometry
                assert display(sidebar, '#{pane_active}') == '1'
            assert len(seen) == 7
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            assert probe() == before
            print('ok - real Ctrl-a Space cycles seven content layouts without moving/restarting the sidebar')

            tm('send-keys', '-t', sidebar, '4')
            wait(lambda: 'Agents · All' in capture(), 'Agents view header')
            wait(lambda: 'No supported agent processes detected' in capture(), 'Agents empty view')
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            tm('send-keys', '-t', sidebar, '1')
            wait(lambda: 'Tree · All' in capture(), 'Tree view restored')
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            print('ok - 4 opens Agents view and 1 returns to Tree in the same fzf process')

            # Tab toggles Tree and Agents (even when Agents view is empty) and
            # returns to Tree from Processes/Buffers; Tab is inert during search.
            tm('send-keys', '-t', sidebar, 'Tab')
            wait(lambda: 'Agents · All' in capture(), 'Tab switches Tree to Agents')
            tm('send-keys', '-t', sidebar, 'Tab')
            wait(lambda: 'Tree · All' in capture(), 'Tab switches Agents back to Tree')
            tm('send-keys', '-t', sidebar, '2')
            wait(lambda: 'Processes' in capture(), 'Processes view')
            tm('send-keys', '-t', sidebar, 'Tab')
            wait(lambda: 'Tree · All' in capture(), 'Tab returns Processes to Tree')
            tm('send-keys', '-t', sidebar, '/')
            wait(lambda: 'search ›' in capture(), 'search input shown')
            tm('send-keys', '-t', sidebar, '-l', 'preview')
            wait(lambda: probe().rstrip('\n').endswith('|preview'), 'search query entered')
            tm('send-keys', '-t', sidebar, 'Tab')
            time.sleep(.15)
            assert probe().rstrip('\n').endswith('|preview'), 'Tab during search must leave query intact'
            tm('send-keys', '-t', sidebar, 'Escape')
            # Let fzf's Escape/Alt timeout expire before sending the Alt-z probe.
            time.sleep(.6)
            wait(lambda: probe().rstrip('\n').endswith('|'), 'Escape clears search query without leaving dock')
            assert display(sidebar, '#{pane_active}') == '1'

            # Outside search, Esc cancels a pending move/delete first, then
            # returns focus to the content pane without closing the dock.
            tm('send-keys', '-t', sidebar, 'M-t')
            wait(lambda: probe().startswith('P:' + pane + '|'), 'pane row selected before move')
            tm('send-keys', '-t', sidebar, 'm')
            wait(lambda: '⇢' in capture(), 'move armed')
            tm('send-keys', '-t', sidebar, 'Escape')
            time.sleep(.6)
            wait(lambda: '⇢' not in capture(), 'Escape cancels pending move')
            assert display(sidebar, '#{pane_active}') == '1', 'canceling move keeps dock focused'
            tm('send-keys', '-t', sidebar, 'Escape')
            wait(lambda: display(sidebar, '#{pane_active}') == '0', 'Escape returns focus to content pane')
            assert {pid for pid, command in descendants() if command == 'fzf'} == fzf_pids
            print('ok - Tab toggles Tree/Agents and Esc leaves search, cancels pending ops, then returns focus')
        finally:
            sp.run([executable, '-L', socket, 'kill-server'], env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)
            if client_process:
                client_process.wait(timeout=5)
            if master is not None:
                os.close(master)
    print('all preview tests passed')


if __name__ == '__main__':
    main()
