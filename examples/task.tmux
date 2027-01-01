#!/usr/bin/env bash
# A standalone module. Only emit fixed labels, even for unexpected pane data.
set -eu
definition='#{?#{m:*F*,#{P:#{?#{==:#{@task_state},failed},F,}}}, FAIL,#{?#{m:*R*,#{P:#{?#{==:#{@task_state},running},R,}}}, RUN,}}'
if [[ ${1:-} == unload ]]; then
    if [[ $(tmux show -gqv @canopy_module_task) == "$definition" ]]; then
        tmux set -gu @canopy_module_task
    fi
else
    tmux set -g @canopy_module_task "$definition"
fi
