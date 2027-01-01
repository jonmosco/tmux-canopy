# shellcheck shell=bash
# Keep native targets except for panes outside the active window. tmux
# resolves a pane range against the current window, even in a nested P loop.
mouse_plan() {
    mouse_rows=off
    local binding saved
    binding=$(tmux list-keys -T root MouseDown1SideStatus 2>/dev/null || :)
    saved=$(tmux show -gqv @sideboard_mouse_binding)
    if [[ $(tmux show -gqv @sideboard_mouse) == on ]]; then
        if [[ $binding == 'bind-key  -T root MouseDown1SideStatus switch-client -t =' ||
              ( -n $saved && $binding == "$saved" ) ]]; then
            mouse_rows=on
        else
            echo 'Sideboard: leaving your MouseDown1SideStatus binding unchanged.' >&2
        fi
    fi
}

mouse_install() {
    local saved
    if [[ $action != unload && ${mouse_rows:-off} == on ]]; then
        tmux bind-key -T root MouseDown1SideStatus if-shell -F \
            '#{m/r:^sb%[0-9]+$,#{mouse_status_range}}' \
            'run-shell -C "switch-client -t #{s/^sb//:mouse_status_range}"' \
            'switch-client -t ='
        tmux set -g @sideboard_mouse_binding "$(tmux list-keys -T root MouseDown1SideStatus)"
    else
        saved=$(tmux show -gqv @sideboard_mouse_binding)
        if [[ -n $saved ]]; then
            if [[ $(tmux list-keys -T root MouseDown1SideStatus 2>/dev/null || :) == "$saved" ]]; then
                tmux bind-key -T root MouseDown1SideStatus switch-client -t =
            fi
            tmux set -gu @sideboard_mouse_binding
        fi
    fi
}

# tmux measures a range in the alignment where it ends. Close the left
# range before moving right. Leading spaces on the right are clipped first,
# so badges keep their positions and the gap is clickable.
mouse_row() {
    local row=$1 target right='#[align=right' close='#[norange' spaces='#{R: ,#{side-status-width}}'
    case $row in
        *'range=window|#{window_index}'*) target='range=window|#{window_index}' ;;
        *'range=session|#{session_id}'*) target='range=session|#{session_id}' ;;
        *'range=pane|#{pane_id}'*)
            target='#{?window_active,range=pane|#{pane_id},range=user|sb#{pane_id}}'
            row=${row//'range=pane|#{pane_id}'/"$target"} ;;
        *) printf '%s' "$row"; return ;;
    esac
    if [[ $row == *"$right"* ]]; then
        row=${row/"$close"/"#[norange]$close"}
        row=${row/"$right"/"#[norange]#[align=right]#[$target]$spaces$right"}
    else
        row=${row/"$close"/"$spaces$close"}
    fi
    printf '%s' "$row"
}

mouse_tree() {
    local rest=$format nl='#[nl]' line
    format=''
    while [[ $rest == *"$nl"* ]]; do
        line=${rest%%"$nl"*}
        rest=${rest#*"$nl"}
        case $line in
            *'range='*'#[norange'*) line=$(mouse_row "$line") ;;
        esac
        format+=$line$nl
    done
    format+=$rest
}
