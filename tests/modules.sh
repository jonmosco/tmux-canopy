#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L outer kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -d -s inner -n work -x 80 -y 15 'sleep 90'
tmux set -g status off \; set -g side-status left \; set -g mouse on \; set -g side-status-width 32
original=$(tmux show -gv side-status-format)
pane=$(tmux split-window -dP -F '#{pane_id}' 'sleep 90')
tmux set -p -t "$pane" @sideboard_badge '!'
tmux set -w synchronize-panes on
tmux new-window -d -n docs 'sleep 90'
tmux set -g @sideboard_before_modules 'sync manual sync'
tmux set -g @sideboard_after_modules 'splits task unknown'
tmux set -g @sideboard_compact_before_modules manual
tmux set -g @sideboard_compact_after_modules ''
tmux set -g @sideboard_header_modules mode
tmux set -g @sideboard_footer_modules sample
tmux set -g @sideboard_module_sample 'footer'
tmux set -g @sideboard_session_modules clients
./sideboard.tmux
installed=$(tmux show -gv side-status-format)
./sideboard.tmux
[[ $(tmux show -gv side-status-format) == "$installed" ]]
tmux set -g @sideboard_after_modules 'invalid-name'
if ./sideboard.tmux; then exit 1; fi
[[ $(tmux show -gv side-status-format) == "$installed" ]]
tmux set -g @sideboard_after_modules 'splits task unknown'

outer_tmux() { tmux -L outer -f /dev/null "$@"; }
outer_tmux new-session -d -s outer -x 80 -y 15 'sleep 90'
outer_tmux set -g status off
outer_tmux respawn-pane -k 'unset TMUX TMUX_PANE; tmux attach -t inner'
check_row() {
    local row=$1 want=$2 grid line i
    for ((i=0;i<60;i++)); do
        grid=$(outer_tmux capture-pane -p)
        line=$(sed -n "${row}p" <<< "$grid")
        [[ $line == "$want"* ]] && return 0
        sleep 0.05
    done
    printf 'Expected row %s to start with <%s>\n%s\n' "$row" "$want" "$grid" >&2
    exit 1
}
check_row 1 NORMAL
check_row 2 'SYNC ! 0:work [2]'
check_row 3 '1:docs'
check_row 4 footer
report=$(./sideboard.tmux doctor)
grep -Eq '^unknown +after +missing$' <<< "$report"
grep -Eq '^sample +footer +registered$' <<< "$report"
[[ $report != *Session-local* && $report == *installed* ]]
[[ $(tmux show -gv side-status-format) == "$installed" ]]
tmux set -g @sideboard_override_sync '#{?synchronize-panes,#[push-default]#[fg=red]S #[default]#[pop-default],}'
check_row 2 'S ! 0:work [2]'
tmux set -gu @sideboard_override_sync
tmux set -g side-status-width 20
check_row 2 'SYNC ! 0:work [2]'
tmux set -g side-status-width 19
check_row 2 '! 0:work*'
tmux rename-window -t inner:1 '界界界界界界界界界界界界界界界'
check_row 3 '1:界界界界界界界界│'
tmux set -g side-status-width 9
check_row 3 '1:界界界│'
tmux rename-window -t inner:1 docs
tmux set -g side-status-width 32
check_row 2 'SYNC ! 0:work [2]'
outer_tmux send-keys C-b
check_row 1 PREFIX
outer_tmux send-keys Escape
check_row 1 NORMAL
tmux copy-mode -t inner:0.0
check_row 1 COPY
tmux send-keys -t inner:0.0 -X cancel
check_row 1 NORMAL
./examples/task.tmux
tmux set -p -t inner:0.0 @task_state running
TMUX_PANE=$pane ./examples/task false && exit 1
check_row 2 'SYNC ! 0:work [2] FAIL'
if [[ -n ${SIDEBOARD_CAPTURE:-} ]]; then
    outer_tmux capture-pane -p > "$SIDEBOARD_CAPTURE"
fi
tmux set -pu -t inner:0.0 @task_state
TMUX_PANE=$pane ./examples/task true
check_row 2 'SYNC ! 0:work [2]*'
TMUX_PANE=$pane ./examples/task ./examples/task false && exit 1
check_row 2 'SYNC ! 0:work [2] FAIL'
TMUX_PANE=$pane ./examples/task bash -c './examples/task true; exit 1' && exit 1
[[ $(tmux show -pv -t "$pane" @task_state) == 'done' ]]
tmux set -p -t "$pane" @task_state running
check_row 2 'SYNC ! 0:work [2] RUN'
./examples/task.tmux unload
check_row 2 'SYNC ! 0:work [2]*'
[[ $(tmux show -gv side-status-format) == "$installed" ]]
tmux bind -n MouseDown1SideStatus set -gF @click '#{mouse_status_range} #{window_name}'
outer_tmux send-keys -l $'\033[<0;3;2M\033[<0;3;2m'
for ((i=0;i<40;i++)); do
    [[ $(tmux show -gqv @click) == 'window work' ]] && break
    sleep 0.05
done
[[ $(tmux show -gqv @click) == 'window work' ]]
# Exercise late registration and real clean/dirty snapshots.
tmux set -g @sideboard_after_modules 'splits git task'
./sideboard.tmux
./examples/git.tmux
mkdir "$dir/repo"
git init -q "$dir/repo"
git_pane=$(tmux new-window -c "$dir/repo" -dP -F '#{pane_id}' -n repo 'sleep 90')
refresh_git() {
    local script="$PWD/examples/git-refresh"
    (cd "$dir/repo"; TMUX_PANE=$git_pane "$script")
}
refresh_git
check_row 4 '2:repo GIT '
[[ $(tmux show -pv -t "$git_pane" @sideboard_git_branch) == "$(git -C "$dir/repo" symbolic-ref --short HEAD)" ]]
touch "$dir/repo/file"
refresh_git
check_row 4 '2:repo GIT*'
./examples/git.tmux unload
check_row 4 '2:repo '
tmux new-session -d -s other 'sleep 90'
tmux link-window -s inner:0 -t other:1
tmux set -t other side-status-format 'local'
outer_tmux new-window -d -n second 'unset TMUX TMUX_PANE; tmux attach -t inner'
for ((i=0;i<40;i++)); do
    [[ $(tmux display -p -t inner "#{session_attached}") == 2 ]] && break
    sleep 0.05
done
tmux list-clients -F "#{client_tty}" | while read -r tty; do tmux refresh-client -S -t "$tty"; done
check_row 2 'inner (2 clients)'
tmux set -g @sideboard_before_modules ''
tmux set -g @sideboard_header_modules unknown
./examples/task.tmux
./sideboard.tmux
check_row 1 'inner (2 clients)'
[[ $(tmux show -v -t other side-status-format) == local ]]
./sideboard.tmux unload
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == "$original" ]]
tmux set -g @sideboard_before_modules 'sync manual'
tmux set -g @sideboard_header_modules mode
./examples/task.tmux unload
tmux set -g side-status-format '#{W:#{@sideboard_slot}#W#{@sideboard_after_slot}#[nl]}'
./sideboard.tmux
check_row 2 'SYNC ! work [2]'
tmux set -g side-status-format 'new #I:#W'
./sideboard.tmux
[[ $(tmux show -gv side-status-format) == 'new #I:#W' ]]
./sideboard.tmux reinstall
[[ $(tmux show -gv side-status-format) == *'new #{E:@sideboard_before}'* ]]
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == 'new #I:#W' ]]
./sideboard.tmux
tmux set -g side-status-format 'theme'
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == theme ]]
# The last semicolon is part of the user's format.
tmux set -gu @sideboard_footer_modules
tmux set -g side-status-format '#I:#W\;'
./sideboard.tmux
[[ $(tmux show -gv side-status-format) == *'#{E:@sideboard_after};'* ]]
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == '#I:#W;' ]]
# Large themes exceed the tmux message limit if sent three times together.
printf -v long_theme '%08000d#I:#W' 0
tmux set -g side-status-format "$long_theme"
./sideboard.tmux
[[ $(tmux show -gv side-status-format) == *'#{E:@sideboard_after}'* ]]
./sideboard.tmux unload
[[ $(tmux show -gv side-status-format) == "$long_theme" ]]
echo 'Sideboard module and rendered sidebar tests passed'
