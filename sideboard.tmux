#!/usr/bin/env bash
# Install references to composable formats, leaving layout and bindings to tmux.
set -eu
cd "$(dirname "$0")"
source lib/modules.sh
source lib/format.sh
source lib/palettes.sh
source lib/doctor.sh
source lib/providers.sh
source lib/drawer.sh
source lib/controls.sh
source lib/mouse.sh
source lib/prompts.sh
source lib/view-theme.sh
source lib/views.sh
source lib/refresh.sh
action=${1:-install}

case $action in
    prompt) shift; prompt_command "$@"; exit 0 ;;
    jump) shift; provider_jump "$@"; exit 0 ;;
    refresh) refresh_visible "${2:-}"; exit 0 ;;
    view) shift; view_command "$@"; exit 0 ;;
    drawer) shift; drawer_command "$@"; exit 0 ;;
    install|doctor|unload|reinstall) ;;
    *) echo 'Usage: sideboard.tmux [prompt|jump|view|drawer|doctor|unload|reinstall]' >&2; exit 2 ;;
esac

read_option side-status-format || {
    echo 'Sideboard requires tmux with side-status support.' >&2
    if [[ $action == doctor ]]; then exit 1; fi
    exit 0
}
current=$value
original=$current
if [[ $action == doctor ]]; then
    doctor_header
elif read_option @sideboard_installed; then
    if [[ $current == "$value" ]]; then
        read_option @sideboard_original
        original=$value
    elif [[ $action != reinstall && $action != unload ]]; then
        # Themes may reapply the same base template on each config reload.
        if ! read_option @sideboard_original || [[ $current != "$value" ]]; then
            echo 'Sideboard: format changed, leaving it alone. Use reinstall to adopt it.' >&2
            exit 0
        fi
    fi
elif [[ $action == unload ]]; then
    exit 0
fi

slots=(before after header footer session)
if [[ $action == unload ]]; then
    palette=inherit
    apply_palette_style
    if [[ $current != "$original" ]]; then write_template side-status-format "$original"; fi
    provider_install
    prompt_controls off
    mouse_install
    view_controls off
    drawer_controls off
    while read -r session_id; do
        drawer_command reset "$session_id"
    done < <(tmux list-sessions -F '#{session_id}')
    for slot in "${slots[@]}" drawer_body measure installed original; do
        tmux set -gu "@sideboard_$slot"
    done
    exit 0
fi

if ! read_option @sideboard_compact_width; then value=20; fi
if [[ ! $value =~ ^[1-9][0-9]{0,3}$ ]]; then
    echo 'Sideboard: compact width must be an integer from 1 to 9999.' >&2
    exit 1
fi
threshold=$value
for slot in "${slots[@]}"; do
    if ! read_option "@sideboard_${slot}_modules"; then
        value=''
        if [[ $slot == before ]]; then value=manual; fi
    fi
    compile_slot "$slot" "$value"
    if read_option "@sideboard_compact_${slot}_modules"; then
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
footer_position=$(tmux show -gqv @sideboard_footer_position)
case $footer_position in
    ''|tree|bottom) ;;
    *) echo 'Sideboard: footer position must be tree or bottom.' >&2; exit 1 ;;
esac
load_palette
if [[ $action == doctor ]]; then exit 0; fi
views=$(tmux show -gqv @sideboard_views)
compile_drawer
mouse_plan
prompts=$(tmux show -gqv @sideboard_prompts)
compose_format
prompt_controls "$prompts"
mouse_install
apply_palette_style
provider_install
if [[ $views == on ]]; then
    write_template @sideboard_theme "$theme"
    if [[ $palette == inherit ]]; then compile_view_theme; else install_palette_rows; fi
fi
# Keep long theme templates in separate commands to fit tmux's message limit.
write_template @sideboard_original "$original"
tmux set -g @sideboard_before "$before" \; set -g @sideboard_after "$after" \; \
    set -g @sideboard_header "$header" \; set -g @sideboard_footer "$footer" \; \
    set -g @sideboard_session "$session"
write_template @sideboard_measure "$measure"
write_template @sideboard_drawer_body "$drawer_body"
write_template @sideboard_installed "$format"
write_template side-status-format "$format"
drawer_controls "$(tmux show -gqv @sideboard_drawer_controls)"
view_controls "$views"
