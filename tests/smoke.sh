#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
cleanup() {
    tmux kill-server 2>/dev/null || true
    rmdir "$dir/tmux-$(id -u)" "$dir" 2>/dev/null || true
}
trap cleanup EXIT
tmux -f /dev/null new-session -d -s test -n work
tmux set -g side-status left
pane=$(tmux split-window -dP -F '#{pane_id}')
tmux set -p -t "$pane" @siderail_badge '!'
./siderail.tmux
first=$(tmux show -gv side-status-format)
./siderail.tmux
[[ $(tmux show -gv side-status-format) == "$first" ]]
[[ $(tmux display -p '#{E:side-status-format}') == *'! 0:work'* ]]
tmux set -pu -t "$pane" @siderail_badge
[[ $(tmux display -p '#{E:side-status-format}') != *'! 0:work'* ]]
[[ $(tmux show -gv side-status) == left ]]
tmux set -g side-status-format 'custom'
./siderail.tmux
[[ $(tmux show -gv side-status-format) == custom ]]
echo 'Siderail smoke test passed'
