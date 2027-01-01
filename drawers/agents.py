"""Read only lifecycle metadata from Canopy. Never request prompt or tool text."""
import os
import re
import subprocess
import sys
import time
from pathlib import Path

NAMES = {"claude": "Claude", "codex": "Codex", "gemini": "Gemini",
         "opencode": "OpenCode", "cursor-agent": "Cursor"}
STATES = {"needs-input": "WAIT", "working": "RUN", "turn-ended": "DONE",
          "interrupted": "STOP", "idle": "IDLE", "done": "DONE"}
FIELDS = ("source", "pane_pid", "process_pid", "process_birth", "status",
          "updated", "since", "subagents")


def run(*args):
    return subprocess.check_output(args, text=True, timeout=3).rstrip("\n")


def identity(root, pid, birth):
    """Match Canopy's Linux start ticks or macOS lstart and walk to the pane."""
    if not re.fullmatch(r"[1-9][0-9]{0,9}", pid) or not birth:
        return False
    try:
        for depth in range(64):
            if sys.platform.startswith("linux"):
                fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
                if fields[0] == "Z" or (not depth and fields[19] != birth):
                    return False
                parent = fields[1]
            else:
                if not depth and run("ps", "-p", pid, "-o", "lstart=").strip() != birth:
                    return False
                parent = run("ps", "-p", pid, "-o", "ppid=").strip()
            if pid == root:
                return True
            if not parent.isdigit() or int(parent) <= 1:
                return False
            pid = parent
    except (IndexError, OSError, UnicodeError, subprocess.SubprocessError):
        return False
    return False


def summary(root, command, report, now):
    source, owner, pid, birth, state, updated, since, children = report
    name = source.rsplit("-", 1)[0]
    if (source != name + "-hook" or name not in NAMES or owner != root
            or state not in STATES or not re.fullmatch(r"[0-9]{1,11}", updated)
            or not 0 <= now - int(updated) <= 86400 or not identity(root, pid, birth)):
        if command in NAMES:
            return 2, NAMES[command] + " open"
        return None
    count = 0
    for record in children.split(";")[:8]:
        parts = record.split(",")
        if (len(parts) == 5 and re.fullmatch(r"[a-zA-Z0-9_-]{1,64}", parts[0])
                and parts[2] in ("working", "needs-input") and parts[3].isdigit()):
            count += 1
            if parts[2] == "needs-input":
                state = "needs-input"
    start = int(updated)
    if re.fullmatch(r"[0-9]{1,11}", since) and 0 < int(since) <= start:
        start = int(since)
    age = now - start
    elapsed = f"{age // 60}m" if age >= 60 else f"{age}s"
    line = f"{STATES[state]} {NAMES[name]} {elapsed}"
    if count:
        line += f" +{count}"
    return (0 if state == "needs-input" else 1), line


def main(session, active):
    single = run("tmux", "show", "-gqv", "@sideboard_agents_scope") == "pane"
    fmt = "#{pane_id} #{window_index}.#{pane_index} #{pane_pid}"
    panes = run("tmux", "list-panes", "-s", "-t", session + ":", "-F", fmt,
                "-f", "#{&&:#{==:#{pane_dead},0},#{||:#{@tmux_canopy_agent_source},"
                      "#{m/r:^(claude|codex|gemini|opencode|cursor-agent)$,#{pane_current_command}}}}")
    rows = []
    fields = ["#{pane_current_command}"] + ["#{@tmux_canopy_agent_" + key + "}" for key in FIELDS]
    for pane in panes.splitlines():
        target, location, root = pane.split()
        if single and target != active:
            continue
        try:
            values = run("tmux", "display", "-p", "-t", target, "\x1f".join(fields)).split("\x1f")
        except (subprocess.SubprocessError, UnicodeError):
            continue
        if len(values) != len(fields):
            continue
        result = summary(root, values[0], values[1:], int(time.time()))
        if result:
            rows.append((result[0], f"{target}\t{location} {result[1]}"))
    for _, line in sorted(rows, key=lambda item: item[0]):
        print(line)
    if not rows:
        print("No reported agents")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
