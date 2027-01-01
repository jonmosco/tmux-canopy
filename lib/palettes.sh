# shellcheck shell=bash
# Background, foreground, selection, accent, muted text and alert.
load_palette() {
    local colors
    palette=$(tmux show -gqv @sideboard_palette)
    case $palette in
        ''|inherit) palette=inherit; return ;;
        dracula)          colors='#282A36 #F8F8F2 #44475A #BD93F9 #BFBFBF #FF5555' ;;
        catppuccin-mocha) colors='#1E1E2E #CDD6F4 #313244 #CBA6F7 #9399B2 #F38BA8' ;;
        tokyo-night)      colors='#1A1B26 #C0CAF5 #292E42 #7AA2F7 #9AA5CE #F7768E' ;;
        nord)             colors='#2E3440 #ECEFF4 #434C5E #88C0D0 #D8DEE9 #BF616A' ;;
        *) echo "Sideboard: unknown palette '$palette' (inherit, dracula, catppuccin-mocha, tokyo-night, nord)." >&2
           return 1 ;;
    esac
    read -r pal_bg pal_fg pal_active pal_accent pal_muted pal_alert <<< "$colors"
}

# Only restore a style we still own. A later theme or manual edit wins.
apply_palette_style() {
    local style
    if [[ $palette == inherit ]]; then
        if ! read_option @sideboard_palette_installed; then return 0; fi
        if [[ $(tmux show -gv side-status-style) == "$value" ]]; then
            read_option @sideboard_palette_original
            write_template side-status-style "$value"
        fi
        tmux set -gu @sideboard_palette_original \; set -gu @sideboard_palette_installed
        return
    fi

    style=$(tmux show -gv side-status-style)
    if read_option @sideboard_palette_installed; then
        if [[ $style != "$value" ]]; then return 0; fi
    else
        write_template @sideboard_palette_original "$style"
    fi
    tmux set -g side-status-style "fg=$pal_fg,bg=$pal_bg"
    write_template @sideboard_palette_installed "$(tmux show -gv side-status-style)"
}

# Share range rows between the session tree and filtered views.
compose_palette() {
    local end='#[norange align=left fill=default default]' windows
    local selected="#[fill=$pal_active bg=$pal_active fg=$pal_accent bold]"
    pal_heading="#[nolist align=left fg=$pal_accent bold]"
    pal_markers='#[list=on]#[list=left-marker]↑#[nl]#[list=right-marker]↓#[nl]'
    pal_window='#[range=window|#{window_index}]#{?window_active,'$selected'❯ ,  }'
    pal_window+='#{?@sideboard_favorite_window,★ ,}#{?#{==:#{@sideboard_view},outline},#{?#{e|>:#{window_panes},1},#{?@sideboard_folded,▸ ,▾ },},}'
    pal_window+='#{E:@sideboard_before}#I:#{q/h:window_name}#{E:@sideboard_after}'
    pal_window+='#{?window_bell_flag,#[fg='$pal_alert']!,}#{?window_activity_flag,●,}#{?window_silence_flag,◌,}#{?window_zoomed_flag,Z,}'$end
    pal_pane='#[range=pane|#{pane_id} fg='$pal_muted']    #{?loop_last_flag,└─,├─} '
    pal_pane+='#{?#{&&:#{window_active},#{pane_active}},#[fg='$pal_accent' bold],}#{?pane_marked,◆ ,}#P #{q/h:pane_current_command}'$end
    pal_session='#[range=session|#{session_id}]#{?#{==:#{session_name},#{client_session}},'$selected'● ,○ }'
    pal_session+='#{?@sideboard_favorite_session,★ ,}#{q/h:session_name}#{E:@sideboard_session} (#{session_windows})'$end
    pal_window="#[fill=$pal_bg]$pal_window"
    pal_pane="#[fill=$pal_bg]$pal_pane"
    pal_session="#[fill=$pal_bg]$pal_session"
    if [[ $mouse_rows == on ]]; then
        pal_window=$(mouse_row "$pal_window")
        pal_pane=$(mouse_row "$pal_pane")
        pal_session=$(mouse_row "$pal_session")
    fi
    windows='#{W:#{?window_active,#[list=focus],}'$pal_window'#[list=on]#[nl]}'
    format=$pal_heading'  #{q/h:client_session}#[default]#[nl]'$pal_markers
    format+='#{?#{e|>:#{server_sessions},1},#{S:'$pal_session'#[nl]#{?#{==:#{session_name},#{client_session}},'$windows',}},'$windows'}#[nolist]'
}

install_palette_rows() {
    write_template @sideboard_row_heading "$pal_heading"
    write_template @sideboard_row_markers "$pal_markers"
    write_template @sideboard_row_window "$pal_window"
    write_template @sideboard_row_pane "$pal_pane"
    write_template @sideboard_row_session "$pal_session"
}
