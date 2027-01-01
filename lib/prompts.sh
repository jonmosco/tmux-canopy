# shellcheck shell=bash
# Per-client options let two clients edit different targets in one session.
# Only expand the generated option name. Quote the result for native drawing.
prompt_header() {
    local label='#{E:##{q/h:@sideboard_label_#{client_pid}#}}'
    local input='#{E:##{q/h:@sideboard_input_#{client_pid}#}}'
    local editing='#{==:#{client_key_table},sideboard-edit}'
    local confirm='#{==:#{client_key_table},sideboard-confirm}'
    local width='#{e|-:#{side-status-width},5}'
    local title='#[default align=left fg=terminal bold] '$label'#[default]#[nl]'
    local field='#[fg=terminal] › #{=-'$width':'$input'}#[reverse] #[default]#[nl]'
    format='#{?'$editing','$title$field',#{?'$confirm','$title',}}'$format
}

# Generate one native table in one pass. No shell process per keystroke.
prompt_keys() {
    local n key char text='@sideboard_input_#{client_pid}'
    local value='#{E:##{@sideboard_input_#{client_pid}#}}'
    local again='switch-client -T sideboard-edit'
    for ((n=32;n<127;n++)); do
        printf -v char '\\%03o' "$n"
        printf -v char '%b' "$char"
        key=$char
        case $n in
            32) key=Space ;;
            59)
                printf 'bind-key -T sideboard-edit ";" { set -gF "%s" "%s#{l:;}" ; %s }\n' "$text" "$value" "$again"
                continue ;;
            34|36|92|126) char="\\$char"; key=$char ;;
        esac
        printf 'bind-key -T sideboard-edit "%s" { set -ag "%s" "%s" ; %s }\n' "$key" "$text" "$char" "$again"
    done
    printf 'bind-key -T sideboard-edit BSpace { set -gF "%s" "#{s/.$//:%s}" ; %s }\n' "$text" "$value" "$again"
    printf 'bind-key -T sideboard-edit C-u { set -g "%s" "" ; %s }\n' "$text" "$again"
    printf 'bind-key -T sideboard-edit Any %s\n' "$again"
    local table keyname op
    for table in sideboard-edit sideboard-confirm; do
        for keyname in Enter Escape C-c y Any; do
            case "$table:$keyname" in
                sideboard-edit:y|sideboard-edit:Any) continue ;;
                sideboard-edit:Enter|sideboard-confirm:y) op=accept ;;
                *) op=cancel ;;
            esac
            printf "bind-key -T %s %s run-shell '#{q:@sideboard_executable} prompt %s #{client_pid} #{q:client_tty}'\n" "$table" "$keyname" "$op"
        done
    done
}

prompt_controls() {
    local name table saved current
    if [[ $1 == on ]]; then
        # Preserve edits to a table after the first installation.
        if read_option @sideboard_prompts_installed; then return 0; fi
        for table in sideboard-edit sideboard-confirm; do
            if tmux list-keys -T "$table" >/dev/null 2>&1; then
                echo "Sideboard: $table key table is already in use." >&2
                return 1
            fi
        done
        prompt_keys | tmux source-file -
        for table in sideboard-edit sideboard-confirm; do
            tmux set -g "@sideboard_keys_$table" "$(tmux list-keys -T "$table" | cksum)"
        done
        tmux set -g @sideboard_prompts_installed 1
    elif read_option @sideboard_prompts_installed; then
        for table in sideboard-edit sideboard-confirm; do
            saved=$(tmux show -gqv "@sideboard_keys_$table")
            current=$(tmux list-keys -T "$table" 2>/dev/null | cksum)
            if [[ $saved == "$current" ]]; then tmux unbind-key -aqT "$table"; fi
            tmux set -gu "@sideboard_keys_$table"
        done
        while read -r name _; do
            if [[ $name =~ ^@sideboard_(label|input|action|target)_[0-9]+$ ]]; then tmux set -gu "$name"; fi
        done < <(tmux show -g)
        tmux set -gu @sideboard_prompts_installed
    fi
}

prompt_command() {
    local op=$1 pid=$2 tty=$3 target=${4:-} input='' label table=sideboard-edit
    [[ $pid =~ ^[0-9]+$ ]] || return 1
    local context session result
    context=$(tmux list-clients -F '#{client_pid} #{session_id} #{side-status}' | awk -v pid="$pid" '$1 == pid {print $2, $3}')
    session=${context% *}
    [[ $session =~ ^\$[0-9]+$ && $context != *' off' ]] || return 0
    read_option @sideboard_prompts_installed || return 0
    if [[ $op == accept || $op == cancel ]]; then
        input=$(tmux show -gqv "@sideboard_input_$pid")
        target=$(tmux show -gqv "@sideboard_target_$pid")
        if [[ $op == accept ]]; then op=$(tmux show -gqv "@sideboard_action_$pid"); fi
        tmux set -gu "@sideboard_input_$pid" \; set -gu "@sideboard_label_$pid" \; \
            set -gu "@sideboard_action_$pid" \; set -gu "@sideboard_target_$pid"
        case $op in
            cancel) return 0 ;;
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
            table=sideboard-confirm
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
    tmux set -g "@sideboard_action_$pid" "$op" \; set -g "@sideboard_target_$pid" "$target" \; \
        set -g "@sideboard_input_$pid" "$input" \; set -g "@sideboard_label_$pid" "$label" \; \
        switch-client -c "$tty" -T "$table"
}
