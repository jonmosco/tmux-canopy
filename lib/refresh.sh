# shellcheck shell=bash
# Native format monitors evaluate once a second. A nonempty time bucket
# changes only at interval boundaries, and only for visible drawer views.
refresh_interval() {
    local name="@sideboard_${1}_refresh_interval"
    if ! read_option "$name"; then value=0; fi
    if [[ ! $value =~ ^(0|[1-9][0-9]{0,3})$ ]]; then
        printf 'Sideboard: %s must be 0 (off) or 1-9999 seconds.\n' "$name" >&2
        return 1
    fi
}

refresh_targets() {
    local mode=$1 active size clients visible
    # S: preserves session scope in L:. Match a real client in that session
    # tall enough for the drawer. Emit each session only once.
    active='#{?#{m/r:^('"$(IFS='|'; echo "${drawer_ids[*]}")"')$,#{@sideboard_drawer_mode}},#{@sideboard_drawer_mode},'"${drawer_ids[0]}"'}'
    size='#{?@sideboard_drawer_size,#{@sideboard_drawer_size},'$drawer_height'}'
    clients='#{L:#{?#{&&:#{==:#{client_session},#{session_name}},#{!:#{client_control_mode}}},#{?#{e|>=:#{client_height},#{e|+:'$size',6}},1,},}}'
    visible='#{&&:#{!=:#{side-status},off},#{==:#{side-status-format},#{@sideboard_installed}}}'
    visible='#{&&:'$visible',#{==:'$drawer_state',on}}'
    visible='#{&&:'$visible',#{==:'$active','$mode'}}'
    if [[ $mode == git ]]; then visible='#{&&:'$visible',#{@sideboard_git_helper}}'; fi
    targets='#{S:#{?#{&&:'$visible','$clients'},#{session_id}:#{pane_id}:'$size' ,}}'
}

refresh_monitor() {
    local mode=$1 seconds=$2 hook="@sideboard_tick_$1" command current targets clock
    command='run-shell -b "#{q:@sideboard_executable} refresh '$mode'"'
    current=$(tmux show -gqv "$hook")
    if [[ -n $current && $current != "$command" ]]; then
        printf 'Sideboard: leaving occupied hook %s unchanged.\n' "$hook" >&2
        return
    fi
    if [[ $seconds == 0 ]]; then
        if [[ $current == "$command" ]]; then
            tmux set-hook -guB "$hook"
            tmux set -gu "$hook" \; set -gu "${hook}_targets"
        fi
        return
    fi
    refresh_targets "$mode"
    tmux set -g "${hook}_targets" "$targets"
    clock='#{?#{E:'$hook'_targets},#{e|/:#{T:#{l:%s}},'$seconds'},}'
    tmux set-hook -gT -B "$hook::$clock" "$command"
}

refresh_visible() {
    local mode=$1 filter session pane drawer_height seen=' '
    [[ $mode == git || $mode == preview ]] || return 2
    filter="#{E:@sideboard_tick_${mode}_targets}"
    # Re-evaluate at dispatch, since visibility can change after the tick.
    while IFS=: read -r session pane drawer_height; do
        [[ $session =~ ^\$[0-9]+$ && $pane =~ ^%[0-9]+$ && $drawer_height =~ ^([3-9]|10)$ ]] || continue
        if [[ $mode == preview ]]; then
            drawer_snapshot "$session" "$pane" "$filter" || :
        elif [[ $seen != *" $pane "* ]]; then
            seen+="$pane "
            ./examples/git-refresh "$pane" || :
        fi
    done < <(tmux display -p "$filter" | tr ' ' '\n')
}
