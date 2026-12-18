#!/usr/bin/env python3
"""Focus-triggered renders reuse the relabel cache; full renders refresh it.

A pane running a host runtime (python3) triggers the relabel path. The cache
stamp distinguishes reuse from re-resolution on every platform: a full render
(or a focus render whose cache is stale/missing) resets the stamp to now, while
a focus render that reuses a fresh cache preserves it. A changed pane pid adds a
new cache entry. This avoids counting ps calls, which Linux does not use (it
walks /proc instead).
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
        cache = temp / 'state.relabel'
        # A compiled binary named python3 so pane_current_command (kernel comm)
        # matches the host-runtime relabel trigger on macOS and Linux alike.
        src = temp / 's.c'
        src.write_text('#include <unistd.h>\nint main(void){sleep(600);return 0;}\n')
        sleeper = temp / 'sleeper'
        sp.run(['cc', '-o', str(sleeper), str(src)], check=True, capture_output=True)
        pybin = temp / 'python3'
        shutil.copy(sleeper, pybin)
        pybin.chmod(0o755)

        def stamp():
            return int(cache.read_text().splitlines()[0])

        try:
            tm('-f', '/dev/null', 'new-session', '-d', '-s', 's', '-x', '120', '-y', '30', 'sleep 600')
            pane = tm('split-window', '-d', '-t', 's:0', '-P', '-F', '#{pane_id}', f'{pybin} 600')
            base = env | {'TMUX': tm('display-message', '-p', '-t', pane, '#{socket_path},#{pid},0'),
                          'TMUX_PANE': pane, 'TMUX_CANOPY_STATE': str(state), 'TMUX_CANOPY_CLIENT': ''}

            def render(focus):
                e = base | ({'TMUX_CANOPY_FOCUS_RENDER': '1'} if focus else {})
                r = sp.run([str(ROOT / 'scripts/tree-source')], env=e,
                           capture_output=True, text=True, timeout=30)
                assert r.returncode == 0, r.stderr
                return r.stdout

            # Full render resolves the host pane and writes a fresh cache.
            full = render(False)
            assert cache.exists(), 'full render writes the relabel cache'
            assert pane in cache.read_text(), 'cache records the host pane'
            t0 = stamp()

            # Focus render reuses the fresh cache: identical rows, stamp preserved
            # (a re-resolution would reset it to now). Sleep across a second so a
            # reset would be observable.
            time.sleep(1.1)
            focus = render(True)
            assert focus == full, 'focus render rows differ from full render'
            assert stamp() == t0, ('focus render must reuse the cache, not re-resolve', stamp(), t0)
            print('ok - a focus render reuses the relabel cache (stamp preserved, rows identical)')

            # A changed pane pid is a cache miss: the new pane is resolved and recorded.
            tm('kill-pane', '-t', pane)
            pane2 = tm('new-window', '-d', '-t', 's:', '-P', '-F', '#{pane_id}', f'{pybin} 600')
            base['TMUX_PANE'] = pane2
            render(True)
            assert pane2 in cache.read_text(), 'a changed pane pid must be re-resolved into the cache'
            print('ok - a changed pane pid invalidates the cached relabel')

            # An expired TTL forces re-resolution: the stamp resets to now.
            render(False)
            lines = cache.read_text().splitlines()
            lines[0] = str(int(time.time()) - 60)
            cache.write_text('\n'.join(lines) + '\n')
            before = int(time.time())
            render(True)
            assert stamp() >= before, 'an expired TTL must reset the stamp (re-resolution)'
            print('ok - an expired relabel TTL forces re-resolution')
        finally:
            sp.run(['tmux', '-L', socket, 'kill-server'], env=env, capture_output=True)


if __name__ == '__main__':
    main()