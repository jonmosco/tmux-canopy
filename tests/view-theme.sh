#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L display kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -d -s demo -n build -x 92 -y 20 "printf '%s\\n' 'Building app' '#[nl] literal' 'Tests passed;' ; sleep 90"
tmux set -g status off \; set -g side-status left \; set -g side-status-width 34
tmux split-window -dh 'sleep 90'
tmux new-window -d -n logs 'sleep 90'
tmux set -g @sideboard_views on
original=$(tmux show -gv side-status-format)
./sideboard.tmux
view() { ./sideboard.tmux view "$1" "\$0"; }
view outline

# Reduced slot-aware layout. Deliberately use different colors and icons
# from Dracula to catch any hardcoded palette or copied row labels.
end='#[norange#,align=left#,fill=none#,default]#[nl]'
base='#[align=left#,fill=blue#,bg=blue#,range='
theme='#[nolist,align=left]#[range=left]toolbar#[norange]#[range=control|1]x#[norange]#[nl]'
theme+='#[align=left,fill=blue]#{?client_prefix,SESSIONS,WINDOWS}#[nl]'
theme+='#[list=on]#[list=left-marker]↑#[nl]#[list=right-marker]↓#[nl]'
theme+='#{S:#{?#{==:#{session_name},#{client_session}},'
theme+=$base'session|#{session_id}]● #{session_name}#{@sideboard_session_slot}'$end','
theme+=$base'session|#{session_id}]○ #{session_name}#{@sideboard_session_slot}'$end'}}'
theme+='#{W:'$base'window|#{window_index}]◇ #{@sideboard_slot}#W#{@sideboard_after_slot}'$end','
theme+=$base'window|#{window_index}#,list=focus]#[fg=red]♦ #{@sideboard_slot}#W#{@sideboard_after_slot}'$end
theme+='#{P:'$base'pane|#{pane_id}]· #{pane_current_command}'$end','
theme+=$base'pane|#{pane_id}]→ #{pane_current_command}'$end'}}'
tmux set -g side-status-format "$theme"
./sideboard.tmux reinstall
outer() { tmux -L display -f /dev/null "$@"; }
outer new-session -d -x 92 -y 20 'unset TMUX TMUX_PANE; tmux attach -t demo'
expect() {
    local grid i
    for ((i=0;i<50;i++)); do
        grid=$(outer capture-pane -p | cut -c1-33)
        if [[ $grid == *"$1"* && $grid != *"${2:-ABSENT}"* ]]; then return 0; fi
        sleep .05
    done
    echo "Expected $1 without ${2:-} in $grid" >&2
    exit 1
}
expect toolbar
expect '♦ ▾ build'
expect '◇ logs'
expect '→ sleep'
expect '· sleep'
[[ $(outer capture-pane -ep) == *$'\033[31m'*'♦'* ]]
outer send-keys C-b M-b
expect 'Enter / Esc'
outer send-keys j
for ((i=0;i<50;i++)); do
    line=$(outer capture-pane -ep | grep '→' || :)
    [[ $line == *$'\033[4m'* ]] && break
    sleep .05
done
[[ $line == *$'\033[4m'* ]]
outer send-keys Escape
expect '♦ ▾ build' 'Enter / Esc'
view windows
expect '♦ build' '→ sleep'
view favorite
view sessions
expect '● demo'
view favorites
expect '♦ ★ build'
view alerts
expect 'alerts  (empty)'
expect toolbar
view outline
tmux set -g side-status-format "$original"
./sideboard.tmux reinstall
expect '0:build' toolbar
[[ -z $(tmux show -gqv @sideboard_row_window) ]]
tmux set -g side-status-format "$theme"
./sideboard.tmux reinstall
expect toolbar
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == "$theme" ]]
[[ -z $(tmux show -gqv @sideboard_row_heading) ]]
echo 'View theme inheritance passed'
