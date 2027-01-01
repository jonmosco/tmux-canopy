#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L outer kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -d -s demo -n build -x 92 -y 20 "printf '%s\\n' 'Building app' '#[nl] literal' 'Tests passed;' ; sleep 90"
tmux set -g status off \; set -g side-status left \; set -g side-status-width 34
tmux split-window -dh 'sleep 90'
tmux new-window -d -n editor "printf '\\033]133;C\\007'; sleep 90"
tmux set -g @sideboard_views on
tmux set -g @sideboard_before_modules 'activity silence bell zoom marks'
tmux set -g @sideboard_after_modules 'history directory command layout'
original=$(tmux show -gv side-status-format)
./sideboard.tmux
outer_tmux() { tmux -L outer -f /dev/null "$@"; }
outer_tmux new-session -d -x 92 -y 20 'unset TMUX TMUX_PANE; tmux attach -t demo'
view() { ./sideboard.tmux view "$1" "\$0"; }
wait_grid() {
    local grid i
    for ((i=0;i<60;i++)); do
        grid=$(outer_tmux capture-pane -p | cut -c1-33)
        if [[ $grid == *"$1"* && $grid != *"${2:-NOT_PRESENT}"* ]]; then return 0; fi
        sleep .05
    done
    printf 'Expected %s without %s\n%s\n' "$1" "${2:-}" "$grid" >&2
    exit 1
}
expect_client() {
    local state i
    for ((i=0;i<60;i++)); do
        state=$(tmux list-clients -F '#{client_key_table}:#{@sideboard_cursor}:#{pane_id}')
        if [[ $state == "$1" ]]; then return 0; fi
        sleep .05
    done
    echo "Expected $1, got $state" >&2
    exit 1
}
wait_grid '0:build H:'
tmux resize-pane -Z
tmux select-pane -m -t %0
wait_grid 'Z ◆ 0:build'
tmux resize-pane -Z
tmux select-pane -M
[[ $(tmux display -p -t %0 '#{E:@sideboard_after}') == *" ${PWD##*/} columns" ]]
[[ $(tmux display -p -t %2 '#{E:@sideboard_after}') == *' sleep '*s' '* ]]
tmux set -g @sideboard_after_modules ''
./sideboard.tmux
./sideboard.tmux drawer pane
wait_grid 'PANE'
outer_tmux send-keys C-b M-v
wait_grid '└─ 1 sleep'
outer_tmux send-keys C-b M-b
expect_client sideboard:@0:%0
outer_tmux send-keys j Down
expect_client sideboard:%1:%0
outer_tmux send-keys m
wait_grid '◆ 1 sleep'
outer_tmux send-keys Space
wait_grid '▸' '└─'
expect_client sideboard:@0:%0
outer_tmux send-keys j
expect_client sideboard:@1:%0
outer_tmux send-keys f
wait_grid '★ 1:editor'
[[ $(outer_tmux capture-pane -p) == *editor*build* ]]
outer_tmux send-keys Enter
expect_client root::%2
outer_tmux send-keys C-b M-b
expect_client sideboard:@1:%2
outer_tmux send-keys M
expect_client root::%1
outer_tmux send-keys C-b M-b
expect_client sideboard:@0:%1
outer_tmux send-keys Space
wait_grid '└─'
outer_tmux send-keys Tab
wait_grid 'windows' '└─'
outer_tmux send-keys Escape
expect_client root::%1
tmux new-session -ds second 'sleep 90'
view sessions
outer_tmux send-keys C-b M-b
expect_client "sideboard:\$0:%1"
outer_tmux send-keys j
expect_client "sideboard:\$1:%1"
outer_tmux send-keys Enter
expect_client root::%3
tmux switch-client -t demo
expect_client root::%1
view favorite
wait_grid '★ demo'
view favorites
wait_grid '★ 1:editor' '0:build'
wait_grid '★ demo'
view alerts
wait_grid 'alerts  (empty)'
tmux set -gw monitor-activity on
tmux set -gw monitor-bell on
tmux new-window -d -t demo: -n ping "sleep .2; printf 'ping\\007'; sleep 90"
wait_grid '2:ping' '1:editor'
wait_grid '!'
wait_grid '●'
tmux set -w -t demo:1 monitor-silence 1
wait_grid '◌'
view next
wait_grid '0:build' 'alerts'
view outline
outer_tmux send-keys C-b M-b
expect_client sideboard:@0:%1
outer_tmux send-keys k
expect_client sideboard:@1:%1
tmux kill-window -t @1
outer_tmux send-keys Enter
expect_client root::%1
wait_grid 'outline' 'Enter / Esc'
tmux bind M-v display-message keep
tmux set -g @sideboard_views off
./sideboard.tmux
[[ $(tmux list-keys -T prefix M-v) == *keep* ]]
[[ -z $(tmux show -qv -t demo @sideboard_view) ]]
if tmux list-keys -T sideboard j 2>/dev/null; then exit 1; fi
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == "$original" ]]
echo 'Native modules and keyboard views passed'
