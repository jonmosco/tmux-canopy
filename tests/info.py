#!/usr/bin/env python3
"""The information popup renders real line breaks for sessions, windows, and panes."""
import os
from pathlib import Path
import subprocess as sp
import tempfile

ROOT = Path(__file__).resolve().parents[1]
socket = f'canopy-info-{os.getpid()}'
env = {k: v for k, v in os.environ.items() if k not in ('TMUX', 'TMUX_PANE')}


def tm(*args):
    result = sp.run(['tmux', '-L', socket, *args], env=env, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, (args, result.stderr)
    return result.stdout.strip()


def main():
    with tempfile.TemporaryDirectory(prefix='canopy-info-'):
        try:
            tm('-f', '/dev/null', 'new-session', '-d', '-s', 'info', '-x', '100', '-y', '30', 'sleep 60')
            pane = tm('display-message', '-p', '-t', 'info:0', '#{pane_id}')
            window, session = tm('display-message', '-p', '-t', pane, '#{window_id} #{session_id}').split()
            base = env | {'TMUX': tm('display-message', '-p', '-t', pane, '#{socket_path},#{pid},0'),
                          'TMUX_CANOPY_INFO_TEST': '1'}

            def info(token):
                result = sp.run([str(ROOT / 'scripts/info'), token], env=base,
                                capture_output=True, text=True, timeout=15)
                assert result.returncode == 0, result.stderr
                # tmux does not expand \n inside a format; a literal one means
                # the whole card collapsed onto a single line.
                assert '\\n' not in result.stdout, result.stdout
                return result.stdout.splitlines()

            lines = info(f'S:{session}')
            assert lines[0] == f'Session info ({session})', lines
            assert len(lines) == 5 and lines[1].startswith('Created: '), lines
            assert 'Windows: 1' in lines and 'Attached clients: 0' in lines, lines

            lines = info(f'W:{window}:{session}')
            assert lines[0].startswith('Window ') and f'({window})' in lines[0], lines
            assert 'Size: 100x30' in lines and 'Panes: 1' in lines, lines

            lines = info(f'P:{pane}')
            assert lines[0] == f'Pane 0 ({pane})', lines
            assert any(line.startswith('PID: ') and line[5:].isdigit() for line in lines), lines
            assert 'Command: sleep' in lines and 'Dead: 0' in lines, lines

            assert info('X:1') == []
            print('ok - information cards render one field per line for sessions, windows, and panes')
        finally:
            sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)


if __name__ == '__main__':
    main()