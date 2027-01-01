#!/usr/bin/env bash
# Exercise the native monitors without forcing a redraw or running Git hooks.
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
outer_tmux() { tmux -L outer -f /dev/null "$@"; }
trap 'outer_tmux kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
repo="$dir/project"
git init -q "$repo"
touch "$dir/output"
tmux -f /dev/null new-session -d -s demo -c "$repo" "tail -f '$dir/output'"
tmux set -g status off \; set -g status-interval 0 \; set -g side-status left \; set -g side-status-width 34
tmux set -g @sideboard_drawer on
tmux set -g @sideboard_drawer_modules 'git preview pane'
./examples/git.tmux
./sideboard.tmux
[[ -z $(tmux show-hooks -gB | grep @sideboard_tick || :) ]]
tmux set -g @sideboard_git_refresh_interval 1
tmux set -g @sideboard_preview_refresh_interval 2
./sideboard.tmux
./sideboard.tmux
[[ $(tmux show-hooks -gB | grep -c @sideboard_tick) == 2 ]]
tmux set -g @sideboard_preview_refresh_interval -1
if ./sideboard.tmux; then exit 1; fi
tmux set -g @sideboard_preview_refresh_interval 2
outer_tmux new-session -d -s outer -x 92 -y 22 'sleep 90'
outer_tmux set -g status off
outer_tmux respawn-pane -k 'unset TMUX TMUX_PANE; tmux attach -t demo'

wait_for() {
    local i grid
    for ((i=0;i<70;i++)); do
        grid=$(outer_tmux capture-pane -p | cut -c1-33)
        if [[ $grid == *"$1"* ]]; then return 0; fi
        sleep 0.1
    done
    printf 'Missing %s in sidebar\n%s\n' "$1" "$grid" >&2
    exit 1
}
ticks() { tmux show-hooks -gBF '#{hook_fire_count}' "@sideboard_tick_$1"; }
idle() {
    local git preview
    git=$(ticks git)
    preview=$(ticks preview)
    sleep 2.3
    [[ $git == "$(ticks git)" && $preview == "$(ticks preview)" ]]
}
# A second session with no client must not cause a background capture.
tmux new-session -d -s hidden 'sleep 90'
tmux set -t hidden @sideboard_drawer_mode preview
wait_for 'Untracked 0'
touch "$repo/new-file"
wait_for 'Untracked 1'
./sideboard.tmux drawer preview
git_before=$(ticks git)
printf '%s\n' '#[nl] literal;' >> "$dir/output"
wait_for '#[nl] literal;'
[[ -z $(tmux show -qv -t hidden @sideboard_snapshot_pane) ]]
[[ $git_before == "$(ticks git)" ]]
tmux set -g side-status off
idle
tmux set -g side-status left
printf 'resumed\n' >> "$dir/output"
wait_for 'resumed'
outer_tmux resize-window -y 10
for ((i=0;i<40;i++)); do
    [[ -z $(tmux display -p '#{E:@sideboard_tick_preview_targets}') ]] && break
    sleep 0.05
done
[[ -z $(tmux display -p '#{E:@sideboard_tick_preview_targets}') ]]
idle
outer_tmux resize-window -y 22
wait_for 'resumed'
./sideboard.tmux drawer toggle
idle
[[ -z $(tmux show -qv @sideboard_snapshot_pane) ]]
./sideboard.tmux drawer pane
idle
./sideboard.tmux drawer git
tmux detach-client -s demo
idle
tmux set -g @sideboard_git_refresh_interval 0
./sideboard.tmux
[[ -z $(tmux show-hooks -gB | grep @sideboard_tick_git || :) ]]
[[ -n $(tmux show-hooks -gB @sideboard_tick_preview) ]]
./sideboard.tmux unload
[[ -z $(tmux show-hooks -gB | grep @sideboard_tick || :) ]]
[[ $(tmux show -gv status-interval) == 0 ]]
echo 'Sideboard visible drawer refresh tests passed'
