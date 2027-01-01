# shellcheck shell=bash
# The drawer is a native footer. Only trusted format definitions use E.
drawer_state='#{?#{!=:#{@canopy_drawer_open},},#{@canopy_drawer_open},#{@canopy_drawer}}'

drawer_config() {
    local id seen=' '
    drawer_ids=()
    if ! read_option @canopy_drawer_modules; then value='pane git preview'; fi
    while IFS= read -r id; do
        [[ -n $id ]] || continue
        if [[ ! $id =~ ^[a-z][a-z0-9_]*$ || $id =~ ^(toggle|next|previous|reset|popup|menu|taller|shorter|click|cycle|choose)$ ]]; then
            echo 'Canopy: invalid drawer module name.' >&2
            return 1
        fi
        [[ $seen != *" $id "* ]] || continue
        drawer_ids+=("$id")
        seen+="$id "
    done <<< "${value// /$'\n'}"
    if [[ ${#drawer_ids[@]} == 0 ]]; then
        echo 'Canopy: configure at least one drawer module.' >&2
        return 1
    fi
    if ! read_option @canopy_drawer_height; then value=7; fi
    if [[ ! $value =~ ^([3-9]|10)$ ]]; then
        echo 'Canopy: drawer height must be 3 to 10 rows.' >&2
        return 1
    fi
    drawer_height=$value
    drawer_active='#{?#{m/r:^('"$(IFS='|'; echo "${drawer_ids[*]}")"')$,#{@canopy_drawer_mode}},#{@canopy_drawer_mode},'"${drawer_ids[0]}"'}'
    drawer_pins=''
    if read_option @canopy_drawer_pinned; then
        while IFS= read -r id; do
            [[ -n $id ]] || continue
            if [[ ! $id =~ ^[a-z][a-z0-9_]*$ || $seen != *" $id "* ]]; then
                echo 'Canopy: pinned drawers must appear in @canopy_drawer_modules.' >&2
                return 1
            fi
            [[ " $drawer_pins " == *" $id "* ]] || drawer_pins+="$id "
        done <<< "${value// /$'\n'}"
    fi
}

# Shared by rendering, one-shot collection and monitor targets. The primary
# takes one slot. Skip its pin when counting slots above another pin.
drawer_gate() {
    local id prior='' rank=2 primary="#{==:$drawer_active,$1}"
    gate="#{&&:$primary,$drawer_fits}"
    for id in $drawer_pins; do
        if [[ $id == "$1" ]]; then
            if [[ -n $prior ]]; then
                rank="#{?#{m/r:^($prior)$,$drawer_active},$((rank-1)),$rank}"
            fi
            gate="#{?$primary,$drawer_fits,#{e|>=:#{client_height},#{e|+:#{e|*:$size,$rank},6}}}"
            return
        fi
        prior+=${prior:+|}$id
        ((++rank))
    done
}

# Keep formats native at redraw time. A session override changes the visible
# row budget without rewriting the shared template for other clients.
drawer_view() {
    local id=$1 idx=$2 title icon line i required frame arrows='' row
    local -a rows
    case $id in
        pane)
            title='PANE  #{pane_id}' icon='▣'
            rows=('Command   #{q/h:pane_current_command}'
                  'Folder    #{q/h:#{b:pane_current_path}}'
                  'Size      #{pane_width} × #{pane_height}'
                  'Window #I   Pane #P   PID #{pane_pid}'
                  'History   #{history_size} lines'
                  'Title     #{q/h:pane_title}')
            ;;
        git)
            title='GIT' icon='⑂'
            local valid='#{&&:#{==:#{pane_current_path},#{@canopy_git_path}},#{m/r:^(clean|dirty)$,#{@canopy_git_state}}}'
            rows=("Branch    #{?$valid,#{q/h:@canopy_git_branch},No snapshot}"
                  "Modified  #{?$valid,#{@canopy_git_modified}#{?@canopy_git_conflicts,  ! #{@canopy_git_conflicts} conflicts,},-}"
                  "Staged    #{?$valid,#{@canopy_git_staged},-}"
                  "Untracked #{?$valid,#{@canopy_git_untracked},-}"
                  "Remote    #{?$valid,#{?#{==:#{@canopy_git_ahead},-},No upstream,↑#{@canopy_git_ahead} ↓#{@canopy_git_behind}},-}"
                  'Folder    #{q/h:#{b:pane_current_path}}')
            ;;
        preview)
            title='PREVIEW  #{pane_id}' icon='›_'
            rows=()
            for ((i=1;i<=9;i++)); do
                line='#{q/h:@canopy_snapshot_'$i'}'
                rows+=("#{?#{==:#{pane_id},#{@canopy_snapshot_pane}},$line,}")
            done
            rows[0]='#{?#{==:#{pane_id},#{@canopy_snapshot_pane}},#{q/h:@canopy_snapshot_1},Refresh to capture this pane}'
            ;;
        *)
            if [[ -n ${workers[idx]} ]]; then
                provider_rows "$id" "$idx"
            else
                title=$id icon='◆'
                rows=('#{E:@canopy_drawer_module_'$id'}')
            fi
            ;;
    esac
    frame='#{?#{!=:#{@canopy_drawer_icons},off},'"$icon"' ,}'
    if [[ $controls == on ]]; then
        arrows='#[align=right]#[range=control|7] ‹ #[norange]#[range=control|9] › #[norange]#[align=left]'
    fi
    view='#[default align=left]#[push-default]'$accent'#[bold]#[range=control|8]'$corner$frame$title'  #[norange]'$arrows'#[default]#[pop-default]'
    if [[ " $drawer_pins " == *" $id "* ]]; then
        # Title controls always operate on the primary drawer.
        view="#{?#{==:$drawer_active,$id},$view,#[default align=left]#[push-default]$accent#[bold]$corner$frame$title#[default]#[pop-default]}"
    fi
    for ((i=0;i<${#rows[@]};i++)); do
        required=$((i+2))
        row='#[nl]#[default align=left]'$text_color$edge${rows[i]}
        if ((required > 3)); then
            # Reserve a closing line for framed views of at least five rows.
            if [[ -n $edge ]] && ((required >= 5)); then ((++required)); fi
            row='#{?#{e|>=:'$size','$required'},'$row',}'
        fi
        view+="$row"
    done
    if [[ -n $edge ]]; then
        view+='#{?#{e|>=:'$size',5},#[nl]#[default align=left]#[push-default]'$accent'╰#{R:─,#{e|-:#{side-status-width},3}}#[default]#[pop-default],}'
    fi
    view+='#[default align=left]'
}

compile_drawer() {
    local i id gate view controls accent text_color edge='' corner='  ' size
    drawer_config
    size='#{?@canopy_drawer_size,#{@canopy_drawer_size},'$drawer_height'}'
    controls=$(tmux show -gqv @canopy_drawer_controls)
    text_color=$(tmux show -gqv @canopy_drawer_text_color)
    if [[ -n $text_color ]]; then
        if [[ ! $text_color =~ ^(#[0-9a-fA-F]{6}|[a-zA-Z][a-zA-Z0-9]*)$ ]]; then
            echo 'Canopy: invalid drawer text color.' >&2
            return 1
        fi
        text_color="#[fg=$text_color]"
    fi
    accent=$(tmux show -gqv @canopy_drawer_color)
    if [[ -z $accent && $palette != inherit ]]; then accent=$pal_accent; fi
    if [[ -n $accent ]]; then
        if [[ ! $accent =~ ^(#[0-9a-fA-F]{6}|[a-zA-Z][a-zA-Z0-9]*)$ ]]; then
            echo 'Canopy: invalid drawer color.' >&2
            return 1
        fi
        accent="#[fg=$accent]"
    fi
    if [[ $(tmux show -gqv @canopy_drawer_border) != off ]]; then
        edge='#[push-default]'$accent'│#[default]#[pop-default]  '
        corner='╭─ '
    fi
    provider_plan
    renders=()
    for ((i=0;i<${#drawer_ids[@]};i++)); do
        drawer_view "${drawer_ids[i]}" "$i"
        renders[i]=$view
        # Keep providers in separate options to bound tmux message sizes.
        view='#{E:@canopy_render_'${drawer_ids[i]}'}'
        if ((i==0)); then drawer_body=$view
        else drawer_body='#{?#{==:#{@canopy_drawer_mode},'"${drawer_ids[i]}"'},'"$view"','"$drawer_body"'}'
        fi
    done
    drawer_fits='#{e|>=:#{client_height},#{e|+:'$size',6}}'
    for id in $drawer_pins; do
        drawer_gate "$id"
        drawer_body+="#{?#{&&:#{!=:$drawer_active,$id},$gate},#[nl]#{E:@canopy_render_$id},}"
    done
    drawer_body='#{?'"$drawer_fits,$drawer_body"',}'
}

drawer_clear() {
    local i
    local -a cmd
    cmd=(set -qu -t "$1" @canopy_snapshot_pane)
    for ((i=1;i<=9;i++)); do
        cmd+=(';' set -qu -t "$1" "@canopy_snapshot_$i")
    done
    tmux "${cmd[@]}"
}

drawer_snapshot() {
    local session=$1 pane=$2 filter=${3:-} line i=0 text limit=$((drawer_height-1))
    local -a cmd
    if ((drawer_height>=5)) && [[ $(tmux show -gqv @canopy_drawer_border) != off ]]; then
        ((--limit))
    fi
    # Plain terminal cells only. Strip controls and trailing blank rows.
    text=$(tmux capture-pane -p -t "$pane") || return 1
    text=$(printf '%s\n' "$text" | LC_ALL=C tr -d '\000-\011\013-\037\177' | tail -n "$limit")
    if [[ -n $filter ]]; then
        local old='#{@canopy_snapshot_pane}'
        for ((i=1;i<=9;i++)); do old+=$'\n'"#{@canopy_snapshot_$i}"; done
        [[ $(tmux display -p -t "$session:" "$old") != "$pane"$'\n'"$text" ]] || return 0
        [[ " $(tmux display -p "$filter")" == *" $session:$pane:$drawer_height "* ]] || return 0
    fi
    cmd=(set -qu -t "$session" @canopy_snapshot_pane)
    i=0
    while IFS= read -r line; do
        ((++i))
        if [[ $line == *';' ]]; then line=${line%?}'\;'; fi
        cmd+=(';' set -t "$session" "@canopy_snapshot_$i" "$line")
    done <<< "$text"
    for ((i++;i<=9;i++)); do cmd+=(';' set -qu -t "$session" "@canopy_snapshot_$i"); done
    tmux "${cmd[@]}" \; set -t "$session" @canopy_snapshot_pane "$pane"
}

drawer_popup() {
    local -a args
    command -v less >/dev/null || { echo 'Canopy: popup needs less.' >&2; return 1; }
    args=(display-popup -E -t "$pane" -w 80% -h 75% -T " Preview $pane ")
    if [[ -n $client ]]; then args+=(-c "$client"); fi
    tmux "${args[@]}" "tmux capture-pane -p -t $pane | LESSSECURE=1 LESS= less -S -X"
}

drawer_collect() {
    local id=$1 session=$2 pane=$3
    if [[ $id == preview ]]; then
        drawer_snapshot "$session" "$pane"
    elif [[ $id == git && $(tmux show -gqv @canopy_git_helper) == "$PWD/examples/git-refresh" ]]; then
        ./examples/git-refresh "$pane"
    else
        provider_collect "$id" "$session" "$pane"
    fi
}

drawer_command() {
    local op=${1:-toggle} session pane mode i index=0 client=${3:-} token height
    session=${2:-$(tmux display -p '#{session_id}')}
    [[ $session =~ ^\$[0-9]+$ ]] || { echo 'Expected a tmux session ID.' >&2; return 2; }
    if [[ $op == reset ]]; then
        drawer_clear "$session"
        tmux set -qu -t "$session" @canopy_drawer_mode \; set -qu -t "$session" @canopy_drawer_open \; \
            set -qu -t "$session" @canopy_drawer_size \; set -qu -t "$session" @canopy_click
        return
    fi
    if [[ $op == click ]]; then
        # The first down also fires during double-click. Let popup cancel it.
        token="$$-$RANDOM"
        tmux set -t "$session" @canopy_click "$token"
        sleep 0.4
        [[ $(tmux show -qv -t "$session" @canopy_click) == "$token" ]] || return 0
        op=next
    fi
    tmux set -qu -t "$session" @canopy_click
    pane=$(tmux display -p -t "$session:" '#{pane_id}')
    [[ $pane =~ ^%[0-9]+$ ]] || return 1
    if [[ $op == popup ]]; then drawer_popup; return; fi
    if ! read_option @canopy_drawer_body; then
        ./tmux-canopy.tmux
        read_option @canopy_drawer_body || { echo 'Canopy: install the sidebar first.' >&2; return 1; }
    fi
    if [[ $op == toggle && $(tmux display -p -t "$session:" "$drawer_state") == on ]]; then
        tmux set -t "$session" @canopy_drawer_open off
        drawer_clear "$session"
        return
    fi
    drawer_config
    height=$(tmux show -qv -t "$session" @canopy_drawer_size)
    if [[ $height =~ ^([3-9]|10)$ ]]; then drawer_height=$height; fi
    mode=$(tmux display -p -t "$session:" '#{@canopy_drawer_mode}')
    for ((i=0;i<${#drawer_ids[@]};i++)); do
        if [[ ${drawer_ids[i]} == "$mode" ]]; then index=$i; break; fi
    done
    mode=${drawer_ids[index]}
    case $op in
        toggle) ;;
        menu|choose) drawer_menu; return ;;
        taller|shorter)
            if [[ $op == taller ]] && ((drawer_height<10)); then ((++drawer_height)); fi
            if [[ $op == shorter ]] && ((drawer_height>3)); then ((--drawer_height)); fi
            tmux set -t "$session" @canopy_drawer_size "$drawer_height"
            ;;
        cycle|next) mode=${drawer_ids[(index+1)%${#drawer_ids[@]}]} ;;
        previous) mode=${drawer_ids[(index+${#drawer_ids[@]}-1)%${#drawer_ids[@]}]} ;;
        *)
            [[ " ${drawer_ids[*]} " == *" $op "* && $op =~ ^[a-z][a-z0-9_]*$ ]] ||
                { echo 'Canopy: unknown drawer module.' >&2; return 2; }
            mode=$op ;;
    esac
    drawer_clear "$session"
    local id gate size=$drawer_height drawer_active=$mode
    local drawer_fits="#{e|>=:#{client_height},$((drawer_height+6))}"
    drawer_collect "$mode" "$session" "$pane"
    for id in $drawer_pins; do
        [[ $id != "$mode" ]] || continue
        drawer_gate "$id"
        [[ -n $(tmux list-clients -t "$session" -F '#{client_name}' -f "#{&&:#{!:#{client_control_mode}},$gate}") ]] || continue
        drawer_collect "$id" "$session" "$pane"
    done
    tmux set -t "$session" @canopy_drawer_mode "$mode" \; set -t "$session" @canopy_drawer_open on
}

# tmux places bottom rows immediately after a short list. Measure the expanded
# rows per client, then fill only unused space outside the scrolling range.
sidebar_padding() {
    local tree=$1 rows height markers=0 separator=$'\037'
    [[ $tree != *'#[list=left-marker]'* ]] || markers=$((markers+1))
    [[ $tree != *'#[list=right-marker]'* ]] || markers=$((markers+1))
    # Ignore escaped hashes (including literal ##[nl] in terminal snapshots).
    # Keep one byte per line break, plus the unterminated last drawer row.
    rows='#{s|[#][#]||:#{E:@canopy_measure}}'
    rows='#{s|[#]\[nl\]|'"$separator"'|:'"$rows"'}'
    rows='#{n:#{s|[^'"$separator"']+||:'"$rows"'}}'
    height='#{e|-:#{client_height},#{?#{==:#{status},on},1,#{?#{==:#{status},off},0,#{status}}}}'
    # Marker lines replace list entries when scrolling. They occupy no
    # additional rows. R emits nothing for nonpositive repeat counts.
    local offset=$((markers-1))
    if [[ $views == on ]]; then offset='#{?@canopy_view_body,1,'$offset'}'; fi
    height='#{e|+:'"$height"','$offset'}'
    padding='#{R:#[nl],#{e|-:'"$height"','"$rows"'}}'
}
