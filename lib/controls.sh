# shellcheck shell=bash
# Leave occupied bindings untouched. Retire a binding only if it still
# expands to the exact command installed by this plugin.
bind_control() {
    local table=$1 key=$2 op=$3 binding installed record="@sideboard_bound_${5:-$3}"
    local group=${4:-drawer}
    local -a runner=(run-shell)
    case "$group:$op" in
        drawer:*) runner+=(-b) ;;
        view:up|view:down|view:cycle|view:browse|view:favorite|view:fold|view:mark)
            runner=(switch-client -T sideboard '\;' run-shell) ;;
    esac
    binding=$(tmux list-keys -T "$table" "$key" 2>/dev/null || :)
    installed=$(tmux show -gqv "$record")
    if [[ $controls == on && -z $binding ]]; then
        tmux bind-key -T "$table" "$key" "${runner[@]}" \
            "#{q:@sideboard_executable} $group $op #{q:session_id} #{q:client_tty}"
        tmux set -g "$record" "$(tmux list-keys -T "$table" "$key")"
    elif [[ -n $installed && $controls != on ]]; then
        if [[ $binding == "$installed" ]]; then tmux unbind-key -T "$table" "$key"; fi
        tmux set -gu "$record"
    elif [[ $controls == on && $binding != "$installed" ]]; then
        printf 'Sideboard: keeping your %s binding for %s.\n' "$table" "$key" >&2
    fi
}

drawer_controls() {
    local controls=$1
    if [[ $action != unload ]]; then
        tmux set -g @sideboard_executable "$PWD/sideboard.tmux"
    elif ! read_option @sideboard_executable; then
        return 0
    fi
    if [[ $controls != on && -z $(tmux show -gqv @sideboard_controls_installed) ]]; then
        if [[ $action == unload ]]; then tmux set -gu @sideboard_executable; fi
        return 0
    fi
    bind_control root MouseDown1SideStatusControl7 previous
    bind_control root MouseDown1SideStatusControl8 click
    bind_control root MouseDown1SideStatusControl9 next
    bind_control root MouseDown3SideStatusControl8 menu
    bind_control root DoubleClick1SideStatusControl8 popup
    bind_control prefix M-d toggle
    bind_control prefix M-i cycle
    bind_control prefix M-m choose
    if [[ $controls == on ]]; then
        tmux set -g @sideboard_controls_installed 1
    else
        tmux set -gu @sideboard_controls_installed
    fi
    if [[ $action == unload ]]; then tmux set -gu @sideboard_executable; fi
}

drawer_menu() {
    local id label key i=0
    local -a items
    items=(display-menu -t "$pane" -T 'Sideboard' -x C -y C)
    if [[ -n $client ]]; then items+=(-c "$client"); fi
    for id in "${drawer_ids[@]}" taller shorter popup toggle; do
        case $id in
            taller) items+=(''); key='+'; label='Taller' ;;
            shorter) key='-'; label='Shorter' ;;
            popup) key=p; label='Terminal popup' ;;
            toggle) key=d; label='Toggle drawer' ;;
            *)
                ((++i))
                key=$i
                if ((i>9)); then key=''; fi
                label=$id
                if [[ $id == "$mode" ]]; then label="● $label"; fi ;;
        esac
        # display-menu expands once, then run-shell expands in the caller.
        items+=("$label" "$key" "run-shell -b '##{q:@sideboard_executable} drawer $id ##{q:session_id} ##{q:client_tty}'")
    done
    # Only numeric, session-checked IDs enter commands. Labels from
    # providers are never parsed as menu formats or shell fragments.
    local target keys=abcefghij limit=$((drawer_height-1))
    if ((drawer_height>=5)) && [[ $(tmux show -gqv @sideboard_drawer_border) != off ]]; then
        ((--limit))
    fi
    if [[ $(tmux display -p -t "$session:" "$drawer_state") == on ]] &&
       read_option "@sideboard_worker_$mode"; then
        for ((i=1;i<=limit;i++)); do
            target=$(tmux show -qv -t "$session" "@sideboard_target_${mode}_$i")
            [[ $target =~ ^%[0-9]+$ ]] || continue
            items+=("Jump to row $i  ($target)" "${keys:i-1:1}" "run-shell -b '##{q:@sideboard_executable} jump $i ##{q:session_id} $target $mode'")
        done
    fi
    tmux "${items[@]}"
}
