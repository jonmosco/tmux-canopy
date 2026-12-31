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
tmux new-window -d -n editor 'sleep 90'
tmux new-window -d -n logs 'sleep 90'
tmux set -g @siderail_header_modules mode
tmux set -g @siderail_drawer_controls on
tmux set -g @siderail_drawer_height 5
tmux set -g @siderail_drawer_color '#AA99FF'
tmux set -g mouse on
tmux bind M-i display-message keep
tmux set -g @siderail_footer_modules sample
tmux set -g @siderail_module_sample 'Queue  2 tasks#[align=right]'
tmux set -g @siderail_drawer_modules 'pane git preview hello'
tmux set -g @siderail_drawer_module_hello 'Custom view'
./siderail.tmux
outer_tmux() { tmux -L outer -f /dev/null "$@"; }
outer_tmux new-session -d -x 92 -y 20 'sleep 90'
outer_tmux set -g status off
outer_tmux respawn-pane -k 'unset TMUX TMUX_PANE; tmux attach -t demo'
drawer() { ./siderail.tmux drawer "$1" "\$0"; }
wait_for() {
    local i grid
    for ((i=0;i<60;i++)); do
        grid=$(outer_tmux capture-pane -p)
        if [[ $1 != 'Preview %1' && $1 != Siderail && ${2:-} != 'Preview %1' ]]; then grid=$(cut -c 1-33 <<< "$grid"); fi
        if [[ $grid == *"$1"* && $grid != *"${2:-NOT_PRESENT}"* ]]; then return 0; fi
        sleep 0.05
    done
    printf 'Wanted %s without %s\n%s\n' "$1" "${2:-}" "$grid" >&2
    exit 1
}
wait_row() {
    local i line
    for ((i=0;i<60;i++)); do
        line=$(outer_tmux capture-pane -p | sed -n "${1}p")
        [[ $line == "$2"* ]] && return 0
        sleep 0.05
    done
    printf 'Expected %s on row %s, got %s\n' "$2" "$1" "$line" >&2
    exit 1
}
wait_for 'Queue  2 tasks' 'PANE'
[[ $(tmux list-keys -T prefix M-i) == *keep* ]]
outer_tmux send-keys C-b M-d
wait_for 'PANE  %0'
wait_row 16 '╭─ ▣ PANE  %0'
tmux set -g status on
wait_row 15 '╭─ ▣ PANE  %0'
tmux set -g status 2
wait_row 14 '╭─ ▣ PANE  %0'
tmux set -g status off
tmux set -g @siderail_drawer_position tree
wait_row 6 '╭─ ▣ PANE  %0'
tmux set -gu @siderail_drawer_position
wait_row 16 '╭─ ▣ PANE  %0'
wait_for 'Size '
tmux set -g @siderail_drawer_height 3
./siderail.tmux
wait_for 'Folder' 'Size '
wait_row 18 '╭─ ▣ PANE  %0'
tmux set -g @siderail_drawer_height 5
./siderail.tmux
wait_for 'Size '
if [[ -n ${SIDERAIL_CAPTURE:-} ]]; then outer_tmux capture-pane -p > "$SIDERAIL_CAPTURE"; fi
tmux select-window -t demo:1
wait_for 'PANE  %1'
tmux select-window -t demo:0
# Publish a snapshot for the current path, independent of the checkout's branch.
tmux set -p -t %0 @siderail_git_path "$PWD"
tmux set -p -t %0 @siderail_git_state dirty
tmux set -p -t %0 @siderail_git_modified 2
tmux set -p -t %0 @siderail_git_branch drawer-demo
outer_tmux send-keys -l $'\033[<0;4;16M\033[<0;4;16m'
wait_for '⑂ GIT'
wait_for 'Branch    drawer-demo'
wait_for 'Modified  2'
outer_tmux send-keys -l $'\033[<0;29;16M\033[<0;29;16m'
wait_for 'PANE  %0'
outer_tmux send-keys -l $'\033[<0;32;16M\033[<0;32;16m'
wait_for '⑂ GIT'
drawer next
wait_for 'PREVIEW  %0'
wait_row 16 '╭─ ›_ PREVIEW  %0'
wait_for '#[nl] literal'
wait_for 'Tests passed;'
tmux select-window -t demo:1
wait_for 'Refresh to capture' 'Tests passed'
drawer next
wait_for 'Custom view'
wait_row 19 '│  Custom view'
[[ -z $(tmux show -qv -t demo @siderail_snapshot_1) ]]
drawer next
wait_for 'PANE  %1'
outer_tmux resize-window -y 17
wait_row 13 '╭─ ▣ PANE  %1'
outer_tmux resize-window -y 10
wait_for 'Queue  2 tasks' 'PANE'
outer_tmux resize-window -y 20
wait_for 'PANE  %1'
drawer taller
wait_row 15 '╭─ ▣ PANE  %1'
drawer shorter
wait_row 16 '╭─ ▣ PANE  %1'
outer_tmux send-keys -l $'\033[<2;5;16M\033[<2;5;16m'
wait_for 'Siderail'
outer_tmux send-keys 2
wait_for '⑂ GIT'
outer_tmux send-keys C-b M-m
wait_for 'Siderail'
outer_tmux send-keys 1
wait_for 'PANE  %1'
drawer toggle
wait_for 'Queue  2 tasks' 'PANE'
drawer git
wait_for '⑂ GIT'
./siderail.tmux
wait_for '⑂ GIT'
tmux new-session -d -s another 'sleep 90'
[[ $(tmux display -p -t another: '#{@siderail_drawer_open}') != on ]]
tmux kill-session -t another
drawer reset
wait_for 'Queue  2 tasks' '⑂ GIT'
if command -v less >/dev/null; then
    drawer pane
    wait_for 'PANE  %1'
    sleep 0.4
    outer_tmux send-keys -l $'\033[<0;5;16M\033[<0;5;16m\033[<0;5;16M\033[<0;5;16m'
    wait_for 'Preview %1'
    outer_tmux send-keys q
    wait_for 'Queue  2 tasks' 'Preview %1'
    sleep 0.5
    wait_for 'PANE  %1' 'Preview %1'
fi
[[ $(tmux list-panes -a | wc -l) -eq 3 ]]
tmux bind M-d display-message replacement
./siderail.tmux unload
[[ $(tmux list-keys -T prefix M-d) == *replacement* ]]
[[ $(tmux list-keys -T prefix M-i) == *keep* ]]
if tmux list-keys -T root MouseDown1SideStatusControl8 2>/dev/null; then exit 1; fi
echo 'Siderail drawer tests passed'
