# shellcheck shell=bash
# Dracula Pro's slot-aware sidebar has complete range rows delimited by
# #[nl]. Use the flat window/pane rows (the last pair of each kind) because
# filtered and pinned views don't follow the original session tree order.
clear_view_theme() {
    tmux set -gu @sideboard_row_window \; set -gu @sideboard_row_pane \; \
        set -gu @sideboard_row_session \; set -gu @sideboard_row_heading \; \
        set -gu @sideboard_row_markers
}

compile_view_theme() {
    local rest=$theme nl='#[nl]' start='#[align=left#,fill=' line row
    local toolbar='' heading='' up='' down='' win='' active='' child='' selected='' current='' other=''
    local before='#{E:@sideboard_before}' session_name='#{session_name}'
    local badges='#{?@sideboard_favorite_window,★ ,}#{?#{==:#{@sideboard_view},outline},#{?#{e|>:#{window_panes},1},#{?@sideboard_folded,▸ ,▾ },},}'
    while [[ $rest == *"$nl"* ]]; do
        line=${rest%%"$nl"*}
        rest=${rest#*"$nl"}
        case $line in
            '#[nolist,'*'#[range=left]'*'range=control|1'*) toolbar=$line ;;
            '#[align=left,fill='*'SESSIONS'*'WINDOWS'*) heading=${line%%]*}']' ;;
            '#[list=on]#[list=left-marker]'*) up=$line ;;
            '#[list=right-marker]'*) down=$line ;;
            *"$start"*'#[norange#,'*'fill=none#,default]')
                row=$start${line#*"$start"}
                case $row in
                    *'range=window|'*"$before"*'#W'*)
                        row=${row//"$before"/"$badges$before"}
                        row=${row//'#W'/'#{q/h:window_name}'}
                        if [[ $row == *'#,list=focus'* ]]; then
                            active=${row//'#,list=focus'/}
                        else
                            win=$row
                        fi ;;
                    *'range=pane|'*'#{pane_current_command}'*)
                        row=${row//'#{pane_current_command}'/'#{q/h:pane_current_command}'}
                        if [[ $line == *'#{P:'* ]]; then child=$row; else selected=$row; fi ;;
                    *'range=session|'*'#{E:@sideboard_session}'*)
                        row=${row//"$session_name"/'#{?@sideboard_favorite_session,★ ,}#{q/h:session_name}'}
                        if [[ $line == *'#{S:'* ]]; then current=$row; else other=$row; fi ;;
                esac ;;
        esac
    done
    # A partial match is insufficient. Leave unfamiliar layouts on the
    # portable renderer, including after switching away from Dracula.
    if [[ -z $toolbar || -z $heading || -z $up || -z $down || -z $win || -z $active ||
          -z $child || -z $selected || -z $current || -z $other ]]; then
        clear_view_theme
        return
    fi
    write_template @sideboard_row_heading "$toolbar$nl$heading"
    write_template @sideboard_row_markers "$up$nl$down$nl"
    write_template @sideboard_row_window '#{?window_active,'"$active,$win"'}'
    write_template @sideboard_row_pane '#{?#{&&:#{window_active},#{pane_active}},'"$selected,$child"'}'
    write_template @sideboard_row_session '#{?#{==:#{session_name},#{client_session}},'"$current,$other"'}'
}

# Keep the actual active row styled by the theme while the cursor moves.
themed_view_row() {
    local type=$1 focus=$2 cursor=$3 highlight='#[list=focus]'
    if [[ -n $cursor ]]; then highlight+='#[underscore]'; fi
    printf '%s' '#{?'"$focus,$highlight"',}#{E:@sideboard_row_'"$type"'}#[list=on]#[nl]'
}
