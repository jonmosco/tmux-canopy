#!/usr/bin/env bash
# Display the active pane's snapshot only while the directory still matches.
set -eu
definition='#{?#{==:#{pane_current_path},#{@siderail_git_path}},#{?#{==:#{@siderail_git_state},dirty}, GIT*,#{?#{==:#{@siderail_git_state},clean}, GIT,}},}'
if [[ ${1:-} == unload ]]; then
    if [[ $(tmux show -gqv @siderail_module_git) == "$definition" ]]; then
        tmux set -gu @siderail_module_git
    fi
else
    tmux set -g @siderail_module_git "$definition"
fi
