#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
cleanup() {
    tmux kill-server 2>/dev/null || true
    rm -rf "$dir"
}
trap cleanup EXIT
tmux -f /dev/null new-session -d -s test -n work
./tmux-canopy.tmux
[[ $(tmux show -gv side-status) == off ]]
tmux set -g side-status left
pane=$(tmux split-window -dP -F '#{pane_id}')
tmux set -p -t "$pane" @canopy_badge '!'
./tmux-canopy.tmux
first=$(tmux show -gv side-status-format)
./tmux-canopy.tmux
[[ $(tmux show -gv side-status-format) == "$first" ]]
[[ $(tmux display -p '#{E:side-status-format}') == *'! 0:work'* ]]
tmux set -p -t test:0.0 @canopy_badge A
[[ $(tmux display -p '#{E:side-status-format}') == *'A ! 0:work'* ]]
tmux set -pu -t test:0.0 @canopy_badge
tmux set -pu -t "$pane" @canopy_badge
[[ $(tmux display -p '#{E:side-status-format}') != *'! 0:work'* ]]
[[ $(tmux show -gv side-status) == left ]]
tmux set -g side-status-format 'custom'
./tmux-canopy.tmux
[[ $(tmux show -gv side-status-format) == custom ]]
echo 'Canopy smoke test passed'
