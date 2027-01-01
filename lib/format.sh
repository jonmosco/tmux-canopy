# shellcheck shell=bash
# Keep trailing newlines in templates. show-options adds one newline of its own.
read_option() {
    value=$(tmux show-options -gv "$1" 2>/dev/null && printf .) || return 1
    value=${value%$'\n.'}
}

decorate_original() {
    local left='#{@canopy_slot}' right='#{@canopy_after_slot}'
    local label='#I:#W' name='#{session_name}' session_slot='#{@canopy_session_slot}'
    local prefix='#{E:@canopy_before}' suffix='#{E:@canopy_after}'
    local session_label='#{session_name}#[norange]'
    local legacy='#{P:#{?@canopy_badge,#{@canopy_badge} ,}}#I:#W'
    # Migrate the exact original prototype insertion.
    format=${original//"$legacy"/"$label"}
    case $format in
        *'#{E:@canopy_before}'*|*'#{E:@canopy_after}'*|*'#{@canopy_badge}'*) return 1 ;;
        *"$left"*|*"$right"*|*"$session_slot"*)
            format=${format//"$left"/"$prefix"}
            format=${format//"$right"/"$suffix"}
            format=${format//"$session_slot"/'#{E:@canopy_session}'}
            ;;
        *"$label"*)
            format=${format//"$label"/"$prefix$label$suffix"}
            if [[ -n $session ]]; then
                format=${format//"$session_label"/"$name"'#{E:@canopy_session}#[norange]'}
            fi
            ;;
        *) return 1 ;;
    esac
}

compose_format() {
    if [[ $palette != inherit ]]; then
        compose_palette
    elif ! decorate_original; then
        # A preset may have temporarily replaced an unsupported custom layout.
        if read_option @canopy_palette_installed; then exec ./tmux-canopy.tmux unload; fi
        exit 0
    fi
    # A rejected fill=none also discards norange and default in that style.
    format=${format//'fill=none#,default]'/'fill=default#,default]'}
    format=${format//'fill=none,default]'/'fill=default,default]'}
    if [[ $mouse_rows == on && $palette == inherit ]]; then mouse_tree; fi
    theme=$format
    if [[ $views == on ]]; then
        format='#{?@canopy_view_body,#{E:@canopy_view_body},#{T:@canopy_theme}}'
    fi
    if [[ -n $header ]]; then format='#{?#{E:@canopy_header},#{E:@canopy_header}#[nl],}'$format; fi
    if [[ $prompts == on ]]; then prompt_header; fi
    # tmux carries the last explicit fill across native line breaks.
    # Reset before padding, even when the final list row is highlighted.
    local bg='#{?#{m:*bg=*,#{E:side-status-style}},#{s|^.*bg=([^#, ]+).*|\1|:#{E:side-status-style}},terminal}'
    format+='#[norange align=left default]#[fill='$bg']'
    local gap='' at_tree='#{==:#{@canopy_drawer_position},tree}'
    sidebar_padding "$theme"
    if [[ -n $footer && $footer_position == bottom ]]; then
        # Measure only visible rows. Move the gap below a tree-positioned
        # drawer, or above a bottom-positioned drawer and the pinned footer.
        local visible='#{&&:#{==:'"$drawer_state"',on},'"$drawer_fits"'}'
        local panel='#{?'"$visible"',#{E:@canopy_drawer_body}#{?#{E:@canopy_footer},#[nl],},}'
        local bottom='#{?#{E:@canopy_footer},#[default]#[align=centre]#{E:@canopy_footer},}'
        measure=$format$panel$bottom
        format+='#[nolist]#{?'"$at_tree"','"$panel$padding,$padding$panel"'}'$bottom
        return
    fi
    if [[ -n $footer ]]; then
        format=$format'#{?#{E:@canopy_footer},#[nolist]#{E:@canopy_footer},}'
        gap='#{?#{E:@canopy_footer},#[nl],}'
    fi
    measure=$format$gap'#{E:@canopy_drawer_body}'
    padding='#{?'"$at_tree"',,'"$padding"'}'
    format+='#{?#{==:'"$drawer_state"',on},#[nolist]'"$gap$padding"'#{E:@canopy_drawer_body},}'
}

# tmux's argv parser consumes a final semicolon as a command separator,
# even when the entire template was one shell argument.
write_template() {
    local text=$2
    if [[ $text == *';' ]]; then text=${text%?}'\;'; fi
    tmux set -g "$1" "$text"
}
