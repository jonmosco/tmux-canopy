# shellcheck shell=bash
# Leave occupied bindings untouched. Retire a binding only if it still
# expands to the exact command installed by this plugin.
bind_control() {
    local table=$1 key=$2 op=$3 binding installed record="@siderail_bound_${5:-$3}"
    local group=${4:-drawer}
    local -a runner=(run-shell)
    case "$group:$op" in
        drawer:*) runner+=(-b) ;;
        view:up|view:down|view:cycle|view:browse|view:favorite|view:fold|view:mark)
            runner=(switch-client -T siderail '\;' run-shell) ;;
    esac
    binding=$(tmux list-keys -T "$table" "$key" 2>/dev/null || :)
    installed=$(tmux show -gqv "$record")
    if [[ $controls == on && -z $binding ]]; then
        tmux bind-key -T "$table" "$key" "${runner[@]}" \
            "#{q:@siderail_executable} $group $op #{q:session_id} #{q:client_tty}"
        tmux set -g "$record" "$(tmux list-keys -T "$table" "$key")"
    elif [[ -n $installed && $controls != on ]]; then
        if [[ $binding == "$installed" ]]; then tmux unbind-key -T "$table" "$key"; fi
        tmux set -gu "$record"
    elif [[ $controls == on && $binding != "$installed" ]]; then
        printf 'Siderail: keeping your %s binding for %s.\n' "$table" "$key" >&2
    fi
}

drawer_controls() {
    local controls=$1
    if [[ $action != unload ]]; then
        tmux set -g @siderail_executable "$PWD/siderail.tmux"
    elif ! read_option @siderail_executable; then
        return 0
    fi
    if [[ $controls != on && -z $(tmux show -gqv @siderail_controls_installed) ]]; then
        if [[ $action == unload ]]; then tmux set -gu @siderail_executable; fi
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
        tmux set -g @siderail_controls_installed 1
    else
        tmux set -gu @siderail_controls_installed
    fi
    if [[ $action == unload ]]; then tmux set -gu @siderail_executable; fi
}

drawer_menu() {
    local id label key i=0
    local -a items
    items=(display-menu -t "$pane" -T 'Siderail' -x C -y C)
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
        items+=("$label" "$key" "run-shell -b '##{q:@siderail_executable} drawer $id ##{q:session_id} ##{q:client_tty}'")
    done
    tmux "${items[@]}"
}
