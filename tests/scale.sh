#!/usr/bin/env bash
# Keep the first pane alive while creating the other windows.
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L outer kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -d -s scale -n first "sleep 90"
tmux set -g status off \; set -g side-status right \; set -g side-status-width 24
tmux set -g @sideboard_before_modules 'manual sync'
tmux set -g @sideboard_after_modules splits
tmux set -g @sideboard_header_modules mode
if [[ -n ${TPM_DIR:-} ]]; then
    mkdir -p "$dir/plugins" "$dir/config/tmux"
    ln -s "$PWD" "$dir/plugins/tmux-sideboard"
    tmux set-environment -g TMUX_PLUGIN_MANAGER_PATH "$dir/plugins/"
    echo "set -g @plugin 'jonmosco/tmux-sideboard'" > "$dir/config/tmux/tmux.conf"
    XDG_CONFIG_HOME="$dir/config" "$TPM_DIR/scripts/source_plugins.sh"
else
    ./sideboard.tmux
fi
[[ $(tmux show -gqv @sideboard_installed) == "$(tmux show -gv side-status-format)" ]]
for ((i=1;i<=100;i++)); do
    printf "new-window -d -n win%d ''\n" "$i"
done > "$dir/windows.conf"
tmux source-file "$dir/windows.conf"
tmux set -p -t scale:100 @sideboard_badge '!'
tmux -L outer -f /dev/null new-session -d -x 80 -y 12 'unset TMUX TMUX_PANE; tmux attach -t scale'
wait_for_row() {
    local i grid
    for ((i=0;i<80;i++)); do
        grid=$(tmux -L outer capture-pane -p)
        [[ $grid == *NORMAL* && $grid == *"$1"* ]] && return 0
        sleep 0.05
    done
    printf 'Missing %s in right sidebar\n%s\n' "$1" "$grid" >&2
    exit 1
}
wait_for_row '0:first'
tmux select-window -t scale:100
wait_for_row '! 100:win100'
tmux select-window -t scale:0
wait_for_row '0:first'
[[ $(tmux list-panes -a | wc -l) -eq 101 ]]
echo 'Sideboard 101-window scrolling test passed'
