# shellcheck shell=bash
# Per-client options let two clients edit different targets in one session.
# Only expand the generated option name. Quote the result for native drawing.
prompt_header() {
    local label='#{E:##{q/h:@canopy_label_#{client_pid}#}}'
    local input='#{E:##{q/h:@canopy_input_#{client_pid}#}}'
    local editing='#{==:#{client_key_table},canopy-edit}'
    local confirm='#{==:#{client_key_table},canopy-confirm}'
    local width='#{e|-:#{side-status-width},5}'
    local title='#[default align=left fg=terminal bold] '$label'#[default]#[nl]'
    local field='#[fg=terminal] › #{=-'$width':'$input'}#[reverse] #[default]#[nl]'
    format='#{?'$editing','$title$field',#{?'$confirm','$title',}}'$format
}

# Generate one native table in one pass. No shell process per keystroke.
prompt_keys() {
    local n key char text='@canopy_input_#{client_pid}'
    local value='#{E:##{@canopy_input_#{client_pid}#}}'
    local again='switch-client -T canopy-edit'
    for ((n=32;n<127;n++)); do
        printf -v char '\\%03o' "$n"
        printf -v char '%b' "$char"
        key=$char
        case $n in
            32) key=Space ;;
            59)
                printf 'bind-key -T canopy-edit ";" { set -gF "%s" "%s#{l:;}" ; %s }\n' "$text" "$value" "$again"
                continue ;;
            34|36|92|126) char="\\$char"; key=$char ;;
        esac
        printf 'bind-key -T canopy-edit "%s" { set -ag "%s" "%s" ; %s }\n' "$key" "$text" "$char" "$again"
    done
    printf 'bind-key -T canopy-edit BSpace { set -gF "%s" "#{s/.$//:%s}" ; %s }\n' "$text" "$value" "$again"
    printf 'bind-key -T canopy-edit C-u { set -g "%s" "" ; %s }\n' "$text" "$again"
    printf 'bind-key -T canopy-edit Any %s\n' "$again"
    local accept="run-shell '#{q:@canopy_executable} prompt accept #{client_pid} #{q:client_tty}'"
    printf 'bind-key -T canopy-edit Enter %s\nbind-key -T canopy-confirm y %s\n' "$accept" "$accept"
    prompt_cancel_keys canopy-edit
    prompt_cancel_keys canopy-confirm
}

# Keep cancellation in the client command queue. A delayed shell cleanup
# could otherwise erase the next prompt's label and target.
prompt_cancel_keys() {
    local table=$1 key
    local -a keys=(Escape C-c)
    if [[ $table == canopy-confirm ]]; then keys+=(Enter Any); fi
    for key in "${keys[@]}"; do
        printf 'bind-key -T %s %s { ' "$table" "$key"
        printf 'set -gu "@canopy_%s_#{client_pid}" ; ' input label action
        printf 'set -gu "@canopy_target_#{client_pid}" }\n'
    done
}

prompt_table_owned() {
    local saved
    saved=$(tmux show -gqv "@canopy_keys_$1")
    [[ $saved == "$(tmux list-keys -T "$1" 2>/dev/null | cksum)" ]]
}

prompt_controls() {
    local name table
    if [[ $1 == on ]]; then
        if read_option @canopy_prompts_installed; then
            # Upgrade v1.0.0 tables on reload, preserving user edits.
            [[ $value == 1 ]] || return 0
            for table in canopy-edit canopy-confirm; do
                prompt_table_owned "$table" || continue
                prompt_cancel_keys "$table" | tmux source-file -
                tmux set -g "@canopy_keys_$table" "$(tmux list-keys -T "$table" | cksum)"
            done
        else
            for table in canopy-edit canopy-confirm; do
                if tmux list-keys -T "$table" >/dev/null 2>&1; then
                    echo "Canopy: $table key table is already in use." >&2
                    return 1
                fi
            done
            prompt_keys | tmux source-file -
            for table in canopy-edit canopy-confirm; do
                tmux set -g "@canopy_keys_$table" "$(tmux list-keys -T "$table" | cksum)"
            done
        fi
        tmux set -g @canopy_prompts_installed 2
    elif read_option @canopy_prompts_installed; then
        for table in canopy-edit canopy-confirm; do
            if prompt_table_owned "$table"; then tmux unbind-key -aqT "$table"; fi
            tmux set -gu "@canopy_keys_$table"
        done
        while read -r name _; do
            if [[ $name =~ ^@canopy_(label|input|action|target)_[0-9]+$ ]]; then tmux set -gu "$name"; fi
        done < <(tmux show -g)
        tmux set -gu @canopy_prompts_installed
    fi
}

prompt_command() {
    local op=$1 pid=$2 tty=$3 target=${4:-} input='' label table=canopy-edit
    [[ $pid =~ ^[0-9]+$ ]] || return 1
    # A v1.0.0 cancellation still queued during an upgrade is obsolete.
    if [[ $op == cancel ]]; then return 0; fi
    local context session result
    context=$(tmux list-clients -F '#{client_pid} #{session_id} #{side-status}' | awk -v pid="$pid" '$1 == pid {print $2, $3}')
    session=${context% *}
    [[ $session =~ ^\$[0-9]+$ && $context != *' off' ]] || return 0
    read_option @canopy_prompts_installed || return 0
    if [[ $op == accept ]]; then
        input=$(tmux show -gqv "@canopy_input_$pid")
        target=$(tmux show -gqv "@canopy_target_$pid")
        op=$(tmux show -gqv "@canopy_action_$pid")
        tmux set -gu "@canopy_input_$pid" \; set -gu "@canopy_label_$pid" \; \
            set -gu "@canopy_action_$pid" \; set -gu "@canopy_target_$pid"
        case $op in
            kill-window) [[ $target =~ ^@[0-9]+$ ]] || return 1; tmux kill-window -t "$target"; return ;;
            kill-pane) [[ $target =~ ^%[0-9]+$ ]] || return 1; tmux kill-pane -t "$target"; return ;;
        esac
        [[ -n $input ]] || return 0
        # A trailing semicolon has a special meaning in tmux argv.
        if [[ $input == *';' ]]; then input=${input%?}'\;'; fi
        # Pass names as literal argv, never a tmux command or shell template.
        if result=$(prompt_apply 2>&1); then return 0; fi
        label=${result:-Try again}
        label=${label%%$'\n'*}
        prompt_open
        return
    fi

    case $op in
        window) label='Rename window'; input=$(tmux display -p -t "$target" '#{window_name}') ;;
        session)
            target=${target:-$session}
            if [[ $target =~ ^[0-9]+$ ]]; then target="\$$target"; fi
            [[ $target =~ ^\$[0-9]+$ ]] || return 1
            label='Rename session'
            input=$(tmux display -p -t "$target:" '#{session_name}') ;;
        new) label='New session' ;;
        select) label='Select window index' ;;
        move) label='Move to index' ;;
        find) label='Find window' ;;
        kill-window|kill-pane)
            table=canopy-confirm
            label="Kill ${op#kill-} $target? (y/n)" ;;
        *) return 1 ;;
    esac
    prompt_open
}

prompt_apply() {
    case $op in
        window) tmux rename-window -n -t "$target" -- "$input" ;;
        session) tmux rename-session -n -t "$target" -- "$input" ;;
        new) tmux new-session -d -s "$input" ;;
        find) tmux find-window -Z -t "$target" -- "$input" ;;
        select) tmux select-window -t "$target:$input" ;;
        move) tmux move-window -s "$target" -t "$session:$input" ;;
        *) return 1 ;;
    esac
}

# Reopen on input errors without printing to the client's message line.
prompt_open() {
    if [[ $input == *';' && $input != *'\;' ]]; then input=${input%?}'\;'; fi
    tmux set -g "@canopy_action_$pid" "$op" \; set -g "@canopy_target_$pid" "$target" \; \
        set -g "@canopy_input_$pid" "$input" \; set -g "@canopy_label_$pid" "$label" \; \
        switch-client -c "$tty" -T "$table"
}
