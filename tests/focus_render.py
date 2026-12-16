#!/usr/bin/env python3
"""Focus-triggered renders reuse the relabel cache; full renders refresh it.

A pane running a host runtime (python3) triggers the relabel path. A full render
resolves it (calling ps); a focus render reuses the cached resolution without ps.
A changed pane pid or an expired TTL forces re-resolution.
"""
import os
from pathlib import Path
import shutil
import subprocess as sp
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
socket = f'canopy-focus-render-{os.getpid()}'
env = {k: v for k, v in os.environ.items() if k not in ('TMUX', 'TMUX_PANE')}
env['TERM'] = 'xterm-256color'
PY = shutil.which('python3')


def tm(*args):
    r = sp.run(['tmux', '-L', socket, *args], env=env, capture_output=True, text=True, timeout=20)
    assert r.returncode == 0, (args, r.stderr)
    return r.stdout.strip()


def main():
    with tempfile.TemporaryDirectory(prefix='canopy-focus-render-') as directory:
        temp = Path(directory)
        state = temp / 'state'
        state.touch()
        counter = temp / 'ps-calls'
        counter.touch()
        # A ps wrapper that counts invocations, so we can prove a focus render
        # skips the process scan entirely.
        shim = temp / 'bin'
        shim.mkdir()
        real_ps = shutil.which('ps')
        (shim / 'ps').write_text(
            '#!/bin/bash\nprintf x >> ' + str(counter) + '\nexec ' + real_ps + ' "$@"\n')
        (shim / 'ps').chmod(0o755)
        try:
            tm('-f', '/dev/null', 'new-session', '-d', '-s', 's', '-x', '120', '-y', '30', 'sleep 600')
            pane = tm('split-window', '-d', '-t', 's:0', '-P', '-F', '#{pane_id}',
                      f'{PY} -c "import time; time.sleep(600)"')
            base = env | {'TMUX': tm('display-message', '-p', '-t', pane, '#{socket_path},#{pid},0'),
                          'TMUX_PANE': pane, 'TMUX_CANOPY_STATE': str(state),
                          'TMUX_CANOPY_CLIENT': '', 'PATH': f'{shim}:{env["PATH"]}'}

            def render(focus):
                e = base | ({'TMUX_CANOPY_FOCUS_RENDER': '1'} if focus else {})
                r = sp.run([str(ROOT / 'scripts/tree-source')], env=e,
                           capture_output=True, text=True, timeout=30)
                assert r.returncode == 0, r.stderr
                return r.stdout

            def calls():
                return counter.stat().st_size

            # Full render resolves the python3 host pane (ps called) and caches it.
            full = render(False)
            assert calls() > 0, 'full render must scan processes'
            assert (state.parent / 'state.relabel').exists(), 'full render writes the relabel cache'

            # Focus render reuses the cache: no ps, identical rows.
            counter.write_text('')
            focus = render(True)
            assert calls() == 0, ('focus render must not scan processes', calls())
            assert focus == full, 'focus render rows differ from full render'
            print('ok - a focus render reuses the relabel cache without scanning processes')

            # A changed pane pid invalidates the cache entry: focus re-resolves.
            tm('kill-pane', '-t', pane)
            pane2 = tm('new-window', '-d', '-t', 's:', '-P', '-F', '#{pane_id}',
                       f'{PY} -c "import time; time.sleep(600)"')
            base['TMUX_PANE'] = pane2
            counter.write_text('')
            render(True)
            assert calls() > 0, 'a changed pane pid must force re-resolution'
            print('ok - a changed pane pid invalidates the cached relabel')

            # An expired TTL forces re-resolution even with a matching pane.
            render(False)  # refresh cache for pane2
            cache = state.parent / 'state.relabel'
            lines = cache.read_text().splitlines()
            lines[0] = str(int(time.time()) - 60)
            cache.write_text('\n'.join(lines) + '\n')
            counter.write_text('')
            render(True)
            assert calls() > 0, 'an expired TTL must force re-resolution'
            print('ok - an expired relabel TTL forces re-resolution')
        finally:
            sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)


if __name__ == '__main__':
    main()