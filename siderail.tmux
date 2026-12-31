#!/usr/bin/env bash
# Install references to composable formats, leaving layout and bindings to tmux.
set -eu
cd "$(dirname "$0")"
source lib/modules.sh
source lib/format.sh
source lib/doctor.sh
action=${1:-install}

case $action in
    install|doctor|unload|reinstall) ;;
    *) echo 'Usage: siderail.tmux [doctor|unload|reinstall]' >&2; exit 2 ;;
esac

read_option side-status-format || {
    echo 'Siderail requires tmux with side-status support.' >&2
    if [[ $action == doctor ]]; then exit 1; fi
    exit 0
}
current=$value
original=$current
if [[ $action == doctor ]]; then
    doctor_header
elif read_option @siderail_installed; then
    if [[ $current == "$value" ]]; then
        read_option @siderail_original
        original=$value
    elif [[ $action != reinstall && $action != unload ]]; then
        # Themes may reapply the same base template on each config reload.
        if ! read_option @siderail_original || [[ $current != "$value" ]]; then
            echo 'Siderail: format changed, leaving it alone. Use reinstall to adopt it.' >&2
            exit 0
        fi
    fi
elif [[ $action == unload ]]; then
    exit 0
fi

slots=(before after header footer session)
if [[ $action == unload ]]; then
    if [[ $current != "$original" ]]; then write_template side-status-format "$original"; fi
    for slot in "${slots[@]}" installed original; do
        tmux set -gu "@siderail_$slot"
    done
    exit 0
fi

if ! read_option @siderail_compact_width; then value=20; fi
if [[ ! $value =~ ^[1-9][0-9]{0,3}$ ]]; then
    echo 'Siderail: compact width must be an integer from 1 to 9999.' >&2
    exit 1
fi
threshold=$value
for slot in "${slots[@]}"; do
    if ! read_option "@siderail_${slot}_modules"; then
        value=''
        if [[ $slot == before ]]; then value=manual; fi
    fi
    compile_slot "$slot" "$value"
    if read_option "@siderail_compact_${slot}_modules"; then
        full=$compiled
        compile_slot "compact_$slot" "$value"
        # Compare numerically so a width of 9 is narrower than 20.
        compiled='#{?#{e|<:#{side-status-width},'$threshold'},'$compiled','$full'}'
    fi
    case $slot in
        before) before=$compiled ;;
        after) after=$compiled ;;
        header) header=$compiled ;;
        footer) footer=$compiled ;;
        session) session=$compiled ;;
    esac
done
if [[ $action == doctor ]]; then exit 0; fi
compose_format
# Keep long theme templates in separate commands to fit tmux's message limit.
write_template @siderail_original "$original"
tmux set -g @siderail_before "$before" \; set -g @siderail_after "$after" \; \
    set -g @siderail_header "$header" \; set -g @siderail_footer "$footer" \; \
    set -g @siderail_session "$session"
write_template @siderail_installed "$format"
write_template side-status-format "$format"
