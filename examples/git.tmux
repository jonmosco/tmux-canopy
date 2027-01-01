#!/usr/bin/env bash
# Display the active pane's snapshot only while the directory still matches.
set -eu
definition='#{?#{==:#{pane_current_path},#{@sideboard_git_path}},#{?#{==:#{@sideboard_git_state},dirty}, GIT*,#{?#{==:#{@sideboard_git_state},clean}, GIT,}},}'
if [[ ${1:-} == unload ]]; then
    if [[ $(tmux show -gqv @sideboard_module_git) == "$definition" ]]; then
        tmux set -gu @sideboard_module_git
    fi
else
    tmux set -g @sideboard_module_git "$definition"
fi

# Use only this provider's hook slots. tmux keeps other array entries intact.
auto=$(tmux show -gqv @sideboard_git_auto)
if [[ ${1:-} == unload ]]; then auto=off; fi
if [[ ${1:-} != unload ]]; then
    tmux set -g @sideboard_git_helper "$(cd "$(dirname "$0")" && pwd)/git-refresh"
fi
command='run-shell -b "#{q:@sideboard_git_helper} #{pane_id}"'
for event in session-window-changed window-pane-changed pane-command-finished; do
    hook="${event}[842]"
    current=$(tmux show -gqv "$hook")
    if [[ $auto == on ]]; then
        if [[ -z $current ]]; then
            tmux set-hook -g "$hook" "$command"
        elif [[ $current != "$command" ]]; then
            printf 'Sideboard: leaving occupied hook %s unchanged.\n' "$hook" >&2
        fi
    elif [[ $current == "$command" ]]; then
        tmux set-hook -gu "$hook"
    fi
done
if [[ ${1:-} == unload ]]; then tmux set -gqu @sideboard_git_helper; fi
