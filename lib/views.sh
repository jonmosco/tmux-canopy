# shellcheck shell=bash
# Generate both the native rows and the ordered ID list for keyboard input
# from the same filters. Never parse window labels or pane output as targets.
view_rows() {
    local name=$1 cursor=$2 kind=$3 window pane session_row alerts split rows='' title
    local win_focus='#{window_active}' session_focus='#{==:#{client_session},#{session_name}}'
    local pane_focus=0
    if [[ -n $cursor ]]; then
        win_focus='#{==:#{window_id},'$cursor'}'
        pane_focus='#{==:#{pane_id},#{@canopy_cursor}}'
        session_focus='#{==:#{session_id},'$cursor'}'
    fi
    alerts='#{||:#{window_bell_flag},#{||:#{window_activity_flag},#{window_silence_flag}}}'
    split='#{e|>:#{window_panes},1}'
    if [[ $kind == ids ]]; then
        window='#{window_id} '
        pane='#{pane_id} '
        session_row='#{session_id} '
    elif [[ $themed == 1 ]]; then
        window=$(themed_view_row window "$win_focus" "$cursor")
        pane=$(themed_view_row pane "$pane_focus" "$cursor")
        session_row=$(themed_view_row session "$session_focus" "$cursor")
    else
        local focus='#[list=focus]#[reverse]' end='#[norange]#[list=on]#[default]#[nl]'
        window='#[fg=terminal]#[range=window|#{window_index}]#{?'$win_focus','$focus',}#{?window_active,❯ ,  }'
        if [[ $name == outline ]]; then
            window+='#{?'$split',#{?@canopy_folded,▸ ,▾ },  }'
        fi
        if [[ $name == alerts ]]; then
            window+='#{?window_bell_flag,! ,}#{?window_activity_flag,● ,}#{?window_silence_flag,◌ ,}'
        fi
        window+='#{?@canopy_favorite_window,★ ,}#{E:@canopy_before}#I:#{q/h:window_name}#{E:@canopy_after}'$end
        pane='#[fg=terminal]#[range=pane|#{pane_id}]#{?'$pane_focus','$focus',}    #{?loop_last_flag,└─,├─} #{?pane_marked,◆ ,}#P #{q/h:pane_current_command}'$end
        session_row='#[fg=terminal]#[range=session|#{session_id}]#{?'$session_focus','$focus',}#{?@canopy_favorite_session,★ ,  }#{q/h:session_name}#{E:@canopy_session} (#{session_windows})'$end
        if read_option @canopy_mouse_binding; then
            window=$(mouse_row "$window")
            pane=$(mouse_row "$pane")
            session_row=$(mouse_row "$session_row")
        fi
    fi
    case $name in
        outline|windows)
            if [[ $name == outline ]]; then
                window+='#{?#{&&:'$split',#{?@canopy_folded,0,1}},#{P:'$pane'},}'
            fi
            rows='#{W:#{?@canopy_favorite_window,'$window',}}#{W:#{?@canopy_favorite_window,,'$window'}}' ;;
        sessions)
            rows='#{S:#{?@canopy_favorite_session,'$session_row',}}#{S:#{?@canopy_favorite_session,,'$session_row'}}' ;;
        favorites)
            rows='#{S:#{?@canopy_favorite_session,'$session_row',}}#{W:#{?@canopy_favorite_window,'$window',}}' ;;
        alerts) rows='#{W:#{?'$alerts','$window',}}' ;;
        *) return 2 ;;
    esac
    if [[ $kind == ids ]]; then
        printf '%s' "$rows"
        return
    fi
    title='#[nolist]#[align=left]#[bold fg=terminal]  '$name
    if [[ $themed == 1 ]]; then title='#{E:@canopy_row_heading}  '$name; fi
    if [[ ${4:-0} == 1 ]]; then title+='  ·  Enter / Esc'; fi
    if [[ $name == favorites || $name == alerts ]]; then
        title+='#{?'"$(view_rows "$name" '' ids)"',,  (empty)}'
    fi
    if [[ $themed == 1 ]]; then
        printf '%s' "$title"'#[align=left fill=default default]#[nl]#{E:@canopy_row_markers}'"$rows"'#[nolist]'
        return
    fi
    printf '%s' "$title"'#[default]#[nl]#[list=on]#[list=left-marker]↑#[nl]#[list=right-marker]↓#[nl]'"$rows"'#[nolist]'
}

view_clear() {
    tmux set -qu -t "$1" @canopy_view_body \; set -qu -t "$1" @canopy_view \; \
        set -qu -t "$1" @canopy_cursor
}

view_toggle() {
    local scope=$1 target=$2 key=$3
    local -a flags=(-t "$target")
    if [[ $scope == -w ]]; then flags+=(-w); fi
    if [[ $(tmux show -qv "${flags[@]}" "$key") == 1 ]]; then
        tmux set -u "${flags[@]}" "$key"
    else
        tmux set "${flags[@]}" "$key" 1
    fi
}

view_command() {
    local op=${1:-next} session=${2:-$(tmux display -p '#{session_id}')} client=${3:-}
    local name cursor current ids id index=-1 i target browsing=0
    local -a order
    [[ $session =~ ^\$[0-9]+$ ]] || return 2
    # tmux can dispatch the next key while run-shell is still working.
    # Serialize read-modify-write operations on this session's cursor.
    view_lock="canopy-view-$session"
    tmux wait-for -L "$view_lock"
    trap 'tmux wait-for -U "$view_lock"' EXIT
    if [[ $op == theme ]]; then view_clear "$session"; return; fi
    if [[ $(tmux show -gqv @canopy_views_installed) != 1 ]]; then
        echo 'Canopy: enable @canopy_views and reload first.' >&2
        return 1
    fi
    local themed=0
    if read_option @canopy_row_window; then themed=1; fi
    name=$(tmux show -qv -t "$session" @canopy_view)
    cursor=$(tmux show -qv -t "$session" @canopy_cursor)
    current=$(tmux display -p -t "$session:" '#{window_id}')
    [[ $current =~ ^@[0-9]+$ ]] || return 1
    case $op in
        outline|windows|sessions|favorites|alerts) name=$op; cursor='' ;;
        next|cycle)
            case $name in
                outline) name=windows ;;
                windows) name=sessions ;;
                sessions) name=favorites ;;
                favorites) name=alerts ;;
                alerts) if [[ $op == next ]]; then view_clear "$session"; return; fi; name=outline ;;
                *) name=outline ;;
            esac
            cursor='' ;;
        browse|up|down|accept|cancel|favorite|fold|mark|jump) name=${name:-outline} ;;
        *) echo 'Views: theme, outline, windows, sessions, favorites, alerts, next, browse, favorite, fold, mark, jump' >&2; return 2 ;;
    esac
    if [[ -z $client ]]; then client=$(tmux display -p -t "$session:" '#{client_tty}'); fi
    ids=$(tmux display -p -t "$session:" "$(view_rows "$name" '' ids)")
    local count=0
    if [[ -n $ids ]]; then
        read -ra order <<< "$ids"
        count=${#order[@]}
    fi
    if [[ $name == sessions ]]; then current=$session; fi
    for ((i=0;i<count;i++)); do
        if [[ ${order[i]} == "${cursor:-$current}" ]]; then index=$i; break; fi
    done
    if ((index < 0)); then
        if [[ -n $cursor || $name == alerts || $name == favorites ]]; then current=''; fi
        cursor=''
    fi
    case $op in
        browse|up|down|cycle)
            browsing=1
            if ((count)); then
                if ((index < 0)); then index=0
                elif [[ $op == up ]]; then index=$(((index+count-1)%count))
                elif [[ $op == down ]]; then index=$(((index+1)%count))
                fi
                cursor=${order[index]}
            fi ;;
        cancel) cursor='' ;;
        favorite|fold|mark)
            id=${cursor:-$current}
            if [[ $id == %* && $op != mark ]]; then
                id=$(tmux display -p -t "$id" '#{window_id}')
            fi
            case "$op:$id" in
                favorite:\$*) view_toggle session "$id" @canopy_favorite_session ;;
                favorite:@*) view_toggle -w "$session:$id" @canopy_favorite_window ;;
                fold:@*) view_toggle -w "$session:$id" @canopy_folded; if [[ -n $cursor ]]; then cursor=$id; fi ;;
                mark:%*) tmux select-pane -m -t "$id" ;;
                mark:@*) tmux select-pane -m -t "$session:$id" ;;
            esac
            if [[ -n $cursor || -n ${3:-} ]]; then browsing=1; fi
            if [[ $name == favorites && $op == favorite ]]; then
                ids=$(tmux display -p -t "$session:" "$(view_rows "$name" '' ids)")
                cursor=${ids%% *}
            fi ;;
        accept|jump)
            target=''
            if [[ $op == jump ]]; then
                if [[ $(tmux display -p '#{pane_marked_set}') == 1 ]]; then
                    target=$(tmux display -p -t '{marked}' '#{session_id}:#{window_id}.#{pane_id}' 2>/dev/null || :)
                fi
            else
                case $cursor in
                    \$*) target=$cursor ;;
                    @*) target="$session:$cursor" ;;
                    %*) target="$session:$(tmux display -p -t "$cursor" '#{window_id}').$cursor" ;;
                esac
            fi
            if [[ -n $target && -n $client ]]; then
                tmux switch-client -c "$client" -t "$target"
            fi
            cursor='' ;;
    esac
    tmux set -t "$session" @canopy_view "$name" \; set -t "$session" @canopy_cursor "$cursor" \; \
        set -t "$session" @canopy_view_body "$(view_rows "$name" "$cursor" rows "$browsing")"
    if ((browsing)) && [[ -z ${3:-} && -n $client ]]; then
        tmux switch-client -c "$client" -T canopy
    fi
}

view_controls() {
    local controls=$1 key op session_id name cursor browsing themed=0
    if [[ $controls != on ]] && ! read_option @canopy_views_installed; then return 0; fi
    bind_control prefix M-v next view view_next
    bind_control prefix M-b browse view view_browse
    while read -r key op; do
        bind_control canopy "$key" "$op" view "view_$key"
    done <<'KEYS'
j down
Down down
k up
Up up
Enter accept
Escape cancel
q theme
Space fold
f favorite
m mark
M jump
Tab cycle
Any cancel
KEYS
    if [[ $controls == on ]]; then
        tmux set -g @canopy_views_installed 1
        if read_option @canopy_row_window; then themed=1; fi
        # Refresh open views on theme reload without moving the client.
        while read -r session_id name cursor; do
            [[ -n $name ]] || continue
            browsing=0
            if [[ -n $cursor ]]; then browsing=1; fi
            tmux set -t "$session_id" @canopy_view_body "$(view_rows "$name" "$cursor" rows "$browsing")"
        done < <(tmux list-sessions -F '#{session_id} #{@canopy_view} #{@canopy_cursor}')
    else
        while read -r session_id; do
            view_clear "$session_id"
        done < <(tmux list-sessions -F '#{session_id}')
        clear_view_theme
        tmux set -gu @canopy_views_installed \; set -gu @canopy_theme
    fi
}
