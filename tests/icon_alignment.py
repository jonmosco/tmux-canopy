#!/usr/bin/env python3
"""The shared app/agent registry sets the icon override order.

tree-source appends one @tmux-canopy-icon-<key> field per unique key and
tree-render.awk reads those fields positionally ($(17+i)). Both now derive
that list from lib/apps.tsv, so check the registry order and the two consumers.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = 'nvim vim shell node python git ssh kubectl claude codex gemini pi omp opencode agent antigravity make top crush copilot grok hermes'.split()


def main():
    keys = []
    seen = set()
    for line in (ROOT / 'lib/apps.tsv').read_text(encoding='utf-8').splitlines():
        if not line or line.startswith('#'):
            continue
        name, key = line.split('\t')[:2]
        assert name and key, line
        if key not in seen:
            seen.add(key)
            keys.append(key)
    assert keys == EXPECTED, f'icon key order changed: {keys}'
    source_text = (ROOT / 'scripts/tree-source').read_text()
    assert 'for app in "${CANOPY_APP_KEYS[@]}"' in source_text, 'tree-source must read the registry key order'
    render_text = (ROOT / 'lib/tree-render.awk').read_text()
    assert 'icon_override[app_keys[i]]=$(17+i)' in render_text, 'tree-render.awk must read overrides from the registry order'
    print('ok - the shared app/agent registry drives the icon key and override order')


if __name__ == '__main__':
    main()
