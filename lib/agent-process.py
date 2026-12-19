#!/usr/bin/env python3
"""Read a tmux snapshot and emit live agent and verified-report records."""
import os
import sys
from agent_kinds import AGENT_KINDS, KINDS, is_carrier, process_name

SEP = '\x1f'


def stat(pid):
    try:
        with open(f'/proc/{pid}/stat', encoding='utf-8') as stream:
            fields = stream.read().rsplit(') ', 1)[1].split()
        return int(fields[1]), fields[19]
    except (OSError, IndexError, ValueError):
        return None


def main():
    owners = {}
    reports = []
    for line in sys.stdin:
        if not line.startswith('P' + SEP):
            continue
        fields = line.rstrip('\n').split(SEP)
        if len(fields) < 24 or fields[8] == '1' or fields[9] == '1':
            continue
        try:
            root = int(fields[16])
        except ValueError:
            continue
        owners[root] = fields[1]
        if fields[17].endswith('-hook') and fields[17][:-5] in AGENT_KINDS:
            reports.append((fields[1], root, fields[17][:-5], fields[22], fields[23]))
    best = {}
    verified = set()
    stat_cache = {}

    name_cache = {}

    def cached_name(pid):
        if pid not in name_cache:
            name_cache[pid] = process_name(str(pid))
        return name_cache[pid]

    def cached_stat(pid):
        if pid not in stat_cache:
            stat_cache[pid] = stat(pid)
        return stat_cache[pid]

    try:
        entries = os.scandir('/proc')
    except OSError:
        return
    with entries:
        for entry in entries:
            if not entry.name.isdigit():
                continue
            name = process_name(entry.name)
            if name not in KINDS:
                continue
            pid = int(entry.name)
            birth = cached_stat(pid)
            if birth is None:
                continue
            current = pid
            carried = True
            kind = KINDS[name]
            for depth in range(128):
                # The pane's root and everything between it and the agent must
                # be carriers (see agent_kinds.CARRIERS); hook reports are
                # verified the same way.
                if current != pid and not is_carrier(cached_name(current), kind):
                    carried = False
                if current in owners:
                    pane = owners[current]
                    if carried and (pane not in best or depth < best[pane][0]):
                        best[pane] = (depth, kind)
                    for report_pane, report_root, report_kind, report_pid, report_birth in reports:
                        if carried and report_pane == pane and report_root == current and \
                                report_kind == kind and report_pid == entry.name and report_birth == birth[1]:
                            verified.add(pane)
                    break
                # Ancestor chains are frequently shared across candidates
                # (siblings under the same shell), so cache stat() lookups
                # instead of reopening /proc/<pid>/stat for the same pid.
                parent = cached_stat(current)
                if parent is None or parent[0] <= 0 or parent[0] == current:
                    break
                current = parent[0]
    for pane, (_, kind) in best.items():
        print(SEP.join(('A', pane, kind)))
    for pane in verified:
        print(SEP.join(('V', pane)))


if __name__ == '__main__':
    main()
