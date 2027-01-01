#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen-256color
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L display kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -ds demo -n builder 'sleep 90'
tmux set -g status off \; set -g side-status left \; set -g side-status-width 34
tmux set -g @canopy_views on \; set -g @canopy_footer_position bottom \; set -g @canopy_footer_modules clock
tmux source-file conf/prompts.conf
./tmux-canopy.tmux
# Simulate an installed 1.0.0 confirmation table and its ownership record.
tmux bind-key -T canopy-confirm Any run-shell 'exit 1'
tmux set -g @canopy_keys_canopy-confirm "$(tmux list-keys -T canopy-confirm | cksum)"
tmux set -g @canopy_prompts_installed 1
./tmux-canopy.tmux
[[ $(tmux list-keys -T canopy-confirm Any) != *run-shell* ]]
[[ $(tmux list-keys -T canopy-edit Escape) != *run-shell* ]]
./tmux-canopy.tmux view outline "\$0"
outer() { tmux -L display -f /dev/null "$@"; }
outer new-session -ds mon -x 95 -y 20 'unset TMUX TMUX_PANE; tmux attach -t demo'
expect() {
    local grid i
    for ((i=0;i<80;i++)); do
        grid=$(outer capture-pane -p | cut -c1-33)
        if [[ $grid == *"$1"* && $grid != *"${2:-ABSENT}"* && ${grid##*$'\n'} == *:* ]]; then return 0; fi
        sleep .04
    done
    printf 'Expected %s without %s and clock at bottom\n%s\n' "$1" "${2:-}" "$grid" >&2
    exit 1
}
expect builder
outer send-keys C-b ,
expect 'Rename window'
outer send-keys C-u n e w Space n a m e x BSpace
expect '› new name '
outer send-keys Enter
expect '0:new name' 'Rename window'
outer send-keys C-b ,
expect 'Rename window'
outer send-keys C-u
outer send-keys -l 'ab#[nl]cd;z'
expect '› ab#[nl]cd;'
outer send-keys Escape
expect '0:new name' 'Rename window'
outer send-keys C-b '$'
expect 'Rename session'
outer send-keys C-u w o r k Enter
expect '0:new name' 'Rename session'
for ((i=0;i<80;i++)); do
    [[ $(tmux list-sessions -F "#{session_name}") == work ]] && break
    sleep .04
done
[[ $(tmux list-sessions -F '#{session_name}') == work ]]
tmux new-window -dn logs 'sleep 90'
outer send-keys C-b "'"
expect 'Select window'
outer send-keys 9 Enter
expect "can't find window"
outer send-keys C-u 1 Enter
expect '❯   1:logs' "can't find window"
outer send-keys C-b '&'
expect 'Kill window'
# Queue a different prompt in the same burst so the old label cannot
# satisfy the assertion. Each cancellation must finish before reopening.
for key in n C-c Enter; do
    outer send-keys "$key" C-b ,
    expect 'Rename window' 'Kill window'
    expect '› logs'
    outer send-keys C-c C-b '&'
    expect 'Kill window' 'Rename window'
done
# A stale shell callback must never erase the current target.
read -r pid tty < <(tmux list-clients -F '#{client_pid} #{client_tty}')
./tmux-canopy.tmux prompt cancel "$pid" "$tty"
[[ $(tmux show -gqv "@canopy_action_$pid") == kill-window ]]
[[ $(tmux show -gqv "@canopy_target_$pid") == @1 ]]
outer send-keys y
expect '0:new name' '1:logs'
[[ $(tmux show -gv status) == off ]]
tmux bind-key -T canopy-confirm Any display-message custom
tmux set -g @canopy_prompts_installed 1
./tmux-canopy.tmux
./tmux-canopy.tmux unload
[[ $(tmux list-keys -T canopy-confirm Any) == *custom* ]]
if tmux list-keys -T canopy-edit 2>/dev/null; then exit 1; fi
echo 'Native sidebar prompts passed'
