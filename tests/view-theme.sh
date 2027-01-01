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
end='#[align=right#,bg=blue] +#[norange#,align=left#,fill=none#,default]#[nl]'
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
tmux set -g mouse on
original_click=$(tmux list-keys -T root MouseDown1SideStatus)
tmux set -g @sideboard_mouse on
tmux set -g @sideboard_drawer_text_color yellow
tmux set -g side-status-style 'fg=white,bg=black'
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
# Click labels, right padding and a pane in another window.
click() {
    local i
    sleep .35 # Separate single clicks from tmux double-clicks.
    outer send-keys -l "$(printf '\033[<0;%s;%sM\033[<0;%s;%sm' "$1" "$2" "$1" "$2")"
    for ((i=0;i<50;i++)); do
        [[ $(tmux list-clients -F '#{pane_id}') == "$3" ]] && return 0
        sleep .05
    done
    outer capture-pane -p >&2
    echo "Click at $1,$2 failed to select $3" >&2
    exit 1
}
click 5 5 %1
click 29 6 %2
click 5 4 %0
click 4 6 %2
click 30 5 %1
click 3 4 %0
expect '→ sleep'
# A highlighted last window must not paint the gap or drawer.
./sideboard.tmux drawer git
expect 'Branch'
tmux new-window -n bright 'sleep 90'
expect '♦ bright'
check_colors() {
    local grid
    grid=$(outer capture-pane -ep)
    [[ $(sed -n '10p' <<< "$grid") != *$'\033[44m'* ]]
    [[ $(grep 'Branch' <<< "$grid") == *$'\033[33m'*'Branch'* ]]
    [[ $(grep 'Branch' <<< "$grid") != *$'\033[44m'* ]]
}
check_colors
tmux kill-window -t demo:2
tmux select-window -t demo:0
expect '♦ ▾ build'
check_colors
./sideboard.tmux drawer reset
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
[[ $(tmux list-keys -T root MouseDown1SideStatus) == "$original_click" ]]
echo 'View theme inheritance passed'

# Switch bundled palettes with a live client and an open view.
tmux set -g side-status-format "$original"
style=$(tmux show -gv side-status-style)
while read -r palette accent; do
    tmux set -g @sideboard_palette "$palette"
    ./sideboard.tmux
    view outline
    expect '▾ 0:build'
    expect '0 sleep'
    [[ $(tmux show -gv @sideboard_row_window) == *"$accent"* ]]
    [[ $(tmux show -gv @sideboard_render_pane) == *"$accent"* ]]
done <<'PALETTES'
dracula #BD93F9
catppuccin-mocha #CBA6F7
tokyo-night #7AA2F7
nord #88C0D0
PALETTES
view theme
expect '❯ ★ 0:build'
tmux new-session -ds other -n test "sleep 90"
tmux refresh-client -S
expect '○ other'
expect '1:logs'
tmux set -g @sideboard_palette unknown
if ./sideboard.tmux 2>/dev/null; then exit 1; fi
[[ $(tmux show -gv @sideboard_row_window) == *'#88C0D0'* ]]
tmux set -g @sideboard_palette inherit
./sideboard.tmux
[[ $(tmux show -gv side-status-style) == "$style" ]]
[[ -z $(tmux show -gqv @sideboard_row_window) ]]
tmux set -g @sideboard_views off \; set -g @sideboard_palette dracula \; set -g @sideboard_drawer_color blue
./sideboard.tmux
expect '○ other'
[[ $(tmux show -gv @sideboard_render_pane) == *'fg=blue'* ]]
tmux bind-key -T root MouseDown1SideStatus display-message custom
./sideboard.tmux
[[ -z $(tmux show -gqv @sideboard_mouse_binding) ]]
tmux set -g side-status-style fg=yellow
./sideboard.tmux unload
[[ $(tmux show -gv side-status-style) == fg=yellow ]]
[[ $(tmux show -gv side-status-format) == "$original" ]]
[[ -z $(tmux show -gqv @sideboard_palette_installed) ]]
tmux set -g side-status-format 'custom layout'
./sideboard.tmux
tmux set -g @sideboard_palette inherit
./sideboard.tmux
[[ $(tmux show -gv side-status-format) == 'custom layout' ]]
[[ $(tmux show -gv side-status-style) == fg=yellow ]]
[[ $(tmux list-keys -T root MouseDown1SideStatus) == *custom ]]
echo 'Bundled palettes passed'
