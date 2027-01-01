# shellcheck shell=bash
doctor_header() {
    local state='not installed'
    if read_option @sideboard_installed; then
        state='format changed'
        if [[ $current == "$value" ]]; then state=installed; fi
    fi
    printf 'Sideboard v0.3.0   %s\n' "$state"
    tmux display-message -p 'tmux #{version}   side-status #{side-status}   width #{side-status-width}'
    if tmux show-options | grep "^side-status-format " >/dev/null; then
        printf 'Session-local format overrides the global template.\n'
    fi
    printf 'Built-ins: manual sync splits mode clients activity bell silence zoom marks favorites directory history command layout date clock\n'
    tmux show -g | awk '/^@sideboard_module_[a-z][a-z0-9_]* / {
        sub(/^@sideboard_module_/, "", $1)
        printf "External: %s\n", $1
    }'
    printf '\n%-20s %-16s %s\n' MODULE SLOT SOURCE
}

doctor_module() {
    local id=$1 slot=$2 source=$3
    if [[ $source == external ]]; then
        if [[ -n $(tmux show -gqv "@sideboard_module_$id") ]]; then
            source=registered
        else
            source=missing
        fi
    elif [[ -n $(tmux show -gqv "@sideboard_override_$id") ]]; then
        source=override
    fi
    printf '%-20s %-16s %s\n' "$id" "$slot" "$source"
}
