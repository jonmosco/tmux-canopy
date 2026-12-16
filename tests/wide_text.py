#!/usr/bin/env python3
"""Rows with wide characters (CJK, fullwidth, emoji) fit the sidebar and keep their edge marks."""
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import tempfile
import unicodedata

ROOT = Path(__file__).resolve().parents[1]
socket = f'canopy-wide-{os.getpid()}'
env = {k: v for k, v in os.environ.items() if k not in ('TMUX', 'TMUX_PANE')}

# Function-level probe: no tmux snapshot needed, so it also runs where tmux
# would scrub non-ASCII output (a C-locale client).
PROBE = r'''BEGIN {
    printf "width=%d\n", text_width("一🚀Ｆ")
    printf "clip2=%s\n", quiet_clip("一abc", 2)
    printf "clip4=%s\n", quiet_clip("一abc", 4)
    density="normal"; width=60; host="x"
    command["%1"]="vim"; pi["%1"]="0"
    title["%1"]="設定ページの修正作業が長すぎるタイトルです"
    printf "title=%s\n", title_detail("%1")
}'''


def tm(*args):
    result = sp.run(['tmux', '-L', socket, *args], env=env, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, (args, result.stderr)
    return result.stdout.strip()


def cells(text):
    return sum(2 if unicodedata.east_asian_width(char) in 'WF' else 1 for char in text)


def utf8_locale():
    listing = sp.run(['locale', '-a'], capture_output=True, text=True, timeout=15).stdout
    for name in ('C.UTF-8', 'C.utf8', 'en_US.UTF-8', 'en_US.utf8'):
        if name in listing.splitlines():
            return name
    return None


def check_widths(directory):
    # Widths and clipping must agree whether awk matches bytes (mawk, or any
    # awk in the C locale) or code points (gawk/BSD awk in a UTF-8 locale).
    probe = Path(directory) / 'probe.awk'
    probe.write_text(PROBE)
    awks = [shutil.which('awk')]
    if shutil.which('gawk'):
        awks.append(shutil.which('gawk'))
    locales = [{'LC_ALL': 'C'}]
    utf8 = utf8_locale()
    if utf8:
        locales.append({'LC_ALL': '', 'LC_CTYPE': utf8, 'LC_COLLATE': 'C'})
    name = '設定ページの修正作業が長すぎるタイトルです'
    expected = {'width': '6', 'clip2': '一', 'clip4': '一ab', 'title': ' ' + name[:15] + '…'}
    checked = 0
    for awk_path in awks:
        for locale_env in locales:
            result = sp.run([awk_path, '-f', str(ROOT / 'lib/tree-render.awk'), '-f', str(probe), '/dev/null'],
                            env=env | locale_env, capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, (awk_path, locale_env, result.stderr)
            values = {}
            for line in result.stdout.splitlines():
                key, sep, value = line.partition('=')
                if sep and key in expected:
                    values[key] = value
            assert values == expected, (awk_path, locale_env, values, result.stderr)
            checked += 1
    print(f'ok - wide-character widths and clipping agree across {checked} awk/locale combinations')


def main():
    with tempfile.TemporaryDirectory(prefix='canopy-wide-') as directory:
        state = Path(directory) / 'state'
        try:
            tm('-f', '/dev/null', 'new-session', '-d', '-s', '作業セッション', '-x', '120', '-y', '30')
            names = {'作業セッション:0': '設定ページの修正作業', 'plain:0': 'settings-page-fix-work'}
            tm('new-session', '-d', '-s', 'plain')
            tm('new-window', '-d', '-t', 'plain:', '-n', 'ＦＵＬＬ 🚀 ローンチ')
            for target, name in names.items():
                tm('rename-window', '-t', target, name)
                tm('split-window', '-d', '-t', target)
            tm('split-window', '-d', '-t', 'plain:1')
            sidebar = tm('split-window', '-d', '-h', '-l', '42', '-t', 'plain:0', '-P', '-F', '#{pane_id}')
            tm('set-option', '-p', '-t', sidebar, '@tmux_canopy', '1')
            width = int(tm('display-message', '-p', '-t', sidebar, '#{pane_width}'))
            folds = []
            for target in ('作業セッション:0', 'plain:0', 'plain:1'):
                window, session = tm('display-message', '-p', '-t', target, '#{window_id} #{session_id}').split()
                folds.append(f'W:{window}:{session}')
            state.write_text('\n'.join(folds) + '\n')
            base = env | {'TMUX': tm('display-message', '-p', '-t', sidebar, '#{socket_path},#{pid},0'),
                          'TMUX_PANE': sidebar, 'TMUX_CANOPY_STATE': str(state), 'TMUX_CANOPY_NUL': '1',
                          'TMUX_CANOPY_HEADER': '1', 'TMUX_CANOPY_CLIENT': '/dev/none'}
            tm('set-option', '-g', '@tmux_canopy_appearance', 'classic')
            result = sp.run([str(ROOT / 'scripts/tree-source')], env=base, capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, result.stderr
            rows = {}
            for record in result.stdout.split('\0'):
                if record.startswith('W:'):
                    token, text = record.split('\t')[:2]
                    rows[token] = re.sub(r'\x1b\[[0-9;]*m', '', text)
            assert len(rows) == 3, rows
            for token, text in rows.items():
                # A folded window carries its pane count at the right edge.
                assert cells(text) <= width - 1, (cells(text), width, text)
                assert re.search(r'\b2p\b', text), text
            print('ok - wide-character names fit the sidebar and keep their edge counts')
            check_widths(directory)
        finally:
            sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)


if __name__ == '__main__':
    main()
