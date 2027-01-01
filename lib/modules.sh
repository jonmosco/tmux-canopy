# shellcheck shell=bash
# Built-ins are trusted inline formats. External definitions are resolved by
# tmux at expansion time, so TPM load order doesn't matter.
compile_slot() {
    local slot=$1 list=$2 id seen=' ' fragment kind LC_ALL=C
    compiled=''
    while IFS= read -r id; do
        [[ -n $id ]] || continue
        if [[ ! $id =~ ^[a-z][a-z0-9_]*$ ]]; then
            printf 'Sideboard: invalid module ID in %s: %s\n' "$slot" "$id" >&2
            return 1
        fi
        [[ $seen != *" $id "* ]] || continue
        seen+="$id "
        kind=builtin
        case "$id" in
            manual) fragment='#{P:#{?@sideboard_badge,#{@sideboard_badge} ,}}' ;;
            sync) fragment='#{?synchronize-panes,SYNC ,}' ;;
            splits) fragment='#{?#{>:#{window_panes},1}, [#{window_panes}],}' ;;
            activity) fragment='#{?window_activity_flag,● ,}' ;;
            bell) fragment='#{?window_bell_flag,! ,}' ;;
            silence) fragment='#{?window_silence_flag,◌ ,}' ;;
            zoom) fragment='#{?window_zoomed_flag,Z ,}' ;;
            marks) fragment='#{?window_marked_flag,◆ ,}' ;;
            favorites) fragment='#{?@sideboard_favorite_window,★ ,}' ;;
            directory) fragment=' #{q/h:#{b:pane_current_path}}' ;;
            history) fragment=' H:#{history_size}/#{history_limit}' ;;
            command) fragment='#{?pane_command_running, #{q/h:pane_current_command} #{pane_command_duration}s,}' ;;
            layout)
                # tmux 3.9 serializes split nodes as h and v in the layout JSON.
                fragment='#{?#{m:*"t":"h"*,#{window_layout}},#{?#{m:*"t":"v"*,#{window_layout}}, mixed, columns},#{?#{m:*"t":"v"*,#{window_layout}}, rows, #{window_width}×#{window_height}}}' ;;
            date) fragment='#{T:#{?@sideboard_date_format,#{@sideboard_date_format},%a %b %d}}' ;;
            clock) fragment='#{T:#{?@sideboard_clock_format,#{@sideboard_clock_format},%H:%M}}' ;;
            mode) fragment='#{?client_prefix,PREFIX,#{?pane_in_mode,#{?#{==:#{pane_mode},copy-mode},COPY,MODE},NORMAL}}' ;;
            clients) fragment='#{?#{>:#{session_attached},1}, (#{session_attached} clients),}' ;;
            *) kind=external; fragment='#{E:@sideboard_module_'$id'}' ;;
        esac
        if [[ $action == doctor ]]; then doctor_module "$id" "$slot" "$kind"; fi
        if [[ $kind == builtin ]]; then
            fragment='#{?@sideboard_override_'$id',#{E:@sideboard_override_'$id'},'$fragment'}'
        fi
        case $seen in
            *' date clock '|*' clock date ') compiled+='  ' ;;
        esac
        compiled+="$fragment"
    done <<< "${list// /$'\n'}"
}
