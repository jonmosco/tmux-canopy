#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
export TERM=screen
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux -L outer kill-server 2>/dev/null || :; tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
tmux -f /dev/null new-session -d -s demo -n work -x 96 -y 22 'sleep 120'
tmux set -g status off \; set -g side-status left \; set -g side-status-width 34
cat >"$dir/custom provider" <<'SCRIPT'
#!/usr/bin/env bash
set -eu
if [[ $1 == describe ]]; then
    echo 'DEMO|+|pane|1'
    exit 0
fi
if [[ -f $TMUX_TMPDIR/fail ]]; then exit 1; fi
printf '%s\t%s\n' "$3" 'literal #[nl] #S;'
echo "$2 $3"
echo third
echo fourth
echo fifth
echo sixth
echo "sample" >> "$TMUX_TMPDIR/count"
SCRIPT
chmod +x "$dir/custom provider"
tmux set -g @canopy_provider_demo "$dir/custom provider"
tmux set -g @canopy_drawer_modules 'pane git preview tasks ssh agents system demo'
tmux set -g @canopy_ssh_production 'prod-*'
# Isolate native change notifications from optional elapsed-time ticks.
for id in tasks ssh agents; do tmux set -g "@canopy_${id}_refresh_interval" 0; done
tmux set -g @canopy_system_refresh_interval 1
tmux set -g @canopy_drawer_controls on
tmux set -g status-interval 0
./tmux-canopy.tmux
./tmux-canopy.tmux
# Reject a broken registration before overwriting the working layout.
installed=$(tmux show -gv side-status-format)
tmux set -g @canopy_provider_demo relative-path
if ./tmux-canopy.tmux; then exit 1; fi
[[ $(tmux show -gv side-status-format) == "$installed" ]]
tmux set -g @canopy_provider_demo "$dir/custom provider"
tmux new-window -dn tools 'sleep 120'
tmux new-session -ds other 'sleep 120'
outer_tmux() { tmux -L outer -f /dev/null "$@"; }
outer_tmux new-session -d -x 96 -y 22 'unset TMUX TMUX_PANE; tmux attach -t demo'
drawer() { ./tmux-canopy.tmux drawer "$1" "\$0"; }
wait_for() {
    local grid i
    for ((i=0;i<80;i++)); do
        grid=$(outer_tmux capture-pane -p | cut -c1-33)
        if [[ $grid == *"$1"* && $grid != *"${2:-NOT_PRESENT}"* ]]; then return 0; fi
        sleep .08
    done
    printf 'Wanted %s without %s\n%s\n' "$1" "${2:-}" "$grid" >&2
    exit 1
}
drawer tasks
wait_for 'No tracked tasks'
TMUX_PANE=%1 ./examples/task false || :
wait_for '1.0 FAIL 1 false'
TMUX_PANE=%1 ./examples/task true
wait_for '1.0 OK true' 'FAIL'
tmux new-window -dn command -t demo: "printf '\\033]133;C\\007'; sleep 90"
wait_for '2.0 RUN sleep'
# Menu selections are tied to the displayed pane, even after reordering.
if ./tmux-canopy.tmux jump 1 "\$0" %1 tasks; then exit 1; fi
[[ $(tmux display -p -t demo: '#{pane_id}') == %0 ]]
tmux kill-window -t demo:2
wait_for 'OK true' 'RUN sleep'
./tmux-canopy.tmux jump 1
[[ $(tmux display -p -t demo: '#{pane_id}') == %1 ]]
tmux select-window -t demo:0
outer_tmux send-keys C-b M-m
for ((i=0;i<60;i++)); do
    [[ $(outer_tmux capture-pane -p) != *'Jump to row 1'* ]] || break
    sleep .05
done
[[ $(outer_tmux capture-pane -p) == *'Jump to row 1'* ]]
outer_tmux send-keys a
for ((i=0;i<60;i++)); do
    [[ $(tmux display -p -t demo: '#{pane_id}') != %1 ]] || break
    sleep .05
done
[[ $(tmux display -p -t demo: '#{pane_id}') == %1 ]]
tmux select-window -t demo:0
tmux set -g @canopy_tasks_scope pane
drawer tasks
wait_for 'No tracked tasks'
drawer ssh
wait_for 'No SSH sessions'
# Never connect to any host. The wrapper must not publish trailing arguments.
# shellcheck disable=SC2016
printf '#!/bin/sh\nwhile [ -d "$TMUX_TMPDIR" ] && [ ! -f "$TMUX_TMPDIR/end" ]; do sleep .1; done\nexit 7\n' > "$dir/ssh"
chmod +x "$dir/ssh"
PATH="$dir:$PATH" TMUX_PANE=%1 ./examples/ssh -p 2222 me@prod-web confidential &
child=$!
wait_for 'PROD me@prod-web:2222' confidential
touch "$dir/end"
wait "$child" || [[ $? == 7 ]]
wait_for 'No SSH sessions'
[[ -z $(tmux show -pqt %1 -v @canopy_ssh_dest) ]]
drawer agents
wait_for 'No reported agents'
pid=$(tmux display -p -t %1 '#{pane_pid}')
if [[ -r /proc/$pid/stat ]]; then birth=$(awk '{print $22}' "/proc/$pid/stat")
else birth=$(ps -p "$pid" -o lstart= | sed 's/^ *//;s/ *$//'); fi
now=$(date +%s)
tmux set -p -t %1 @tmux_canopy_agent_source codex-hook \; \
    set -p -t %1 @tmux_canopy_agent_status working \; \
    set -p -t %1 @tmux_canopy_agent_pane_pid "$pid" \; \
    set -p -t %1 @tmux_canopy_agent_process_pid "$pid" \; \
    set -p -t %1 @tmux_canopy_agent_process_birth "$birth" \; \
    set -p -t %1 @tmux_canopy_agent_subagents "a,child,needs-input,$now,private" \; \
    set -p -t %1 @tmux_canopy_agent_updated "$now"
wait_for 'WAIT Codex' private
wait_for '+1'
tmux set -p -t %1 @tmux_canopy_agent_process_birth wrong
drawer agents
wait_for 'No reported agents'
tmux set -p -t %1 @tmux_canopy_agent_process_birth "$birth"
tmux set -p -t %1 @tmux_canopy_agent_updated 1
drawer agents
wait_for 'No reported agents'
tmux set -p -t %1 @tmux_canopy_agent_updated "$(date +%s)" \; \
    set -p -t %1 @tmux_canopy_agent_subagents '' \; \
    set -p -t %1 @tmux_canopy_agent_status '#[nl]unsafe'
drawer agents
wait_for 'No reported agents' unsafe
drawer system
wait_for 'CPU '
wait_for 'RAM '
wait_for 'Disk '
wait_for 'Load '
wait_for 'Up '
drawer demo
wait_for 'literal #[nl] #S;' sixth
wait_for 'fifth'
drawer shorter
wait_for 'fourth' fifth
tmux select-window -t demo:1
wait_for "\$0 %1"
tmux set -t other @canopy_drawer_mode demo
[[ -z $(tmux show -qv -t other @canopy_data_demo_1) ]]
touch "$dir/fail"
drawer demo
wait_for 'Provider unavailable' literal
drawer toggle
sleep .4
before=$(wc -l < "$dir/count")
sleep 2
[[ $(wc -l < "$dir/count") == "$before" ]]
# Two pins fit beside the primary at five rows each. Repeated IDs and
# selecting a pin must never duplicate a section.
tmux set -g @canopy_drawer_height 5
tmux set -g @canopy_drawer_pinned 'agents git agents'
tmux set -g @canopy_git_refresh_interval 60
./examples/git.tmux
./tmux-canopy.tmux
drawer reset
drawer pane
wait_for 'No reported agents'
wait_for 'Branch'
grid=$(outer_tmux capture-pane -p)
[[ $grid == *PANE*AGENTS*GIT* ]]
[[ $(grep -c AGENTS <<< "$grid") == 1 ]]
[[ $(grep -c '›' <<< "$grid") == 1 ]]
[[ -n $(tmux display -p '#{E:@canopy_tick_git_targets}') ]]
drawer taller
wait_for AGENTS GIT
[[ -z $(tmux display -p '#{E:@canopy_tick_git_targets}') ]]
drawer agents
wait_for GIT PANE
[[ $(outer_tmux capture-pane -p | grep -c AGENTS) == 1 ]]
[[ -n $(tmux display -p '#{E:@canopy_tick_git_targets}') ]]
drawer git
wait_for AGENTS PANE
[[ $(outer_tmux capture-pane -p) == *GIT*AGENTS* ]]
[[ -n $(tmux display -p '#{E:@canopy_tick_agents_targets}') ]]
drawer toggle
wait_for work AGENTS
[[ -z $(tmux display -p '#{E:@canopy_tick_agents_targets}#{E:@canopy_tick_git_targets}') ]]
./examples/git.tmux unload
tmux set -gu @canopy_git_refresh_interval
tmux set -g @canopy_drawer_modules 'pane git'
if ./tmux-canopy.tmux; then exit 1; fi
tmux set -gu @canopy_drawer_pinned
./tmux-canopy.tmux
[[ -z $(tmux show -gqv @canopy_data_system_1) ]]
[[ -z $(tmux show -qv -t demo @canopy_data_demo_1) ]]
[[ -z $(tmux show-hooks -gB | grep @canopy_tick || :) ]]
[[ $(tmux show -gqv @canopy_provider_demo) == "$dir/custom provider" ]]
./tmux-canopy.tmux unload
[[ $(tmux show -p -t %1 -v @tmux_canopy_agent_source) == codex-hook ]]
echo 'Canopy drawer providers passed'
