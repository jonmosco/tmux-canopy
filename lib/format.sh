# shellcheck shell=bash
# Keep trailing newlines in templates. show-options adds one newline of its own.
read_option() {
    value=$(tmux show-options -gv "$1" 2>/dev/null && printf .) || return 1
    value=${value%$'\n.'}
}

compose_format() {
    local left='#{@sideboard_slot}' right='#{@sideboard_after_slot}'
    local label='#I:#W' name='#{session_name}' session_slot='#{@sideboard_session_slot}'
    local prefix='#{E:@sideboard_before}' suffix='#{E:@sideboard_after}'
    local session_label='#{session_name}#[norange]'
    local legacy='#{P:#{?@sideboard_badge,#{@sideboard_badge} ,}}#I:#W'
    # Migrate the exact original prototype insertion.
    format=${original//"$legacy"/"$label"}
    case $format in
        *'#{E:@sideboard_before}'*|*'#{E:@sideboard_after}'*|*'#{@sideboard_badge}'*) exit 0 ;;
        *"$left"*|*"$right"*|*"$session_slot"*)
            format=${format//"$left"/"$prefix"}
            format=${format//"$right"/"$suffix"}
            format=${format//"$session_slot"/'#{E:@sideboard_session}'}
            ;;
        *"$label"*)
            format=${format//"$label"/"$prefix$label$suffix"}
            if [[ -n $session ]]; then
                format=${format//"$session_label"/"$name"'#{E:@sideboard_session}#[norange]'}
            fi
            ;;
        *) exit 0 ;;
    esac
    theme=$format
    if [[ $views == on ]]; then
        format='#{?@sideboard_view_body,#{E:@sideboard_view_body},#{T:@sideboard_theme}}'
    fi
    if [[ -n $header ]]; then format='#{?#{E:@sideboard_header},#{E:@sideboard_header}#[nl],}'$format; fi
    local gap=''
    if [[ -n $footer ]]; then
        format=$format'#{?#{E:@sideboard_footer},#[nolist]#{E:@sideboard_footer},}'
        gap='#{?#{E:@sideboard_footer},#[nl],}'
    fi
    measure=$format$gap'#{E:@sideboard_drawer_body}'
    drawer_padding "$theme"
    format+='#{?#{==:'"$drawer_state"',on},#[nolist]'"$gap$padding"'#{E:@sideboard_drawer_body},}'
}

# tmux's argv parser consumes a final semicolon as a command separator,
# even when the entire template was one shell argument.
write_template() {
    local text=$2
    if [[ $text == *';' ]]; then text=${text%?}'\;'; fi
    tmux set -g "$1" "$text"
}
