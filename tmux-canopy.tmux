#!/usr/bin/env bash

# Stock macOS ships Bash 3.2. The libraries below need 4.4 (associative arrays,
# NUL-delimited reads) and would fail with dozens of cryptic errors, so stop
# first with one clear message. This block must parse under Bash 3.2.
if ((BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
  canopy_old_bash="tmux-canopy needs Bash 4.4 or newer, but this is Bash ${BASH_VERSION%%[( ]*}. On macOS run: brew install bash (and put /opt/homebrew/bin or /usr/local/bin before /bin in the PATH that tmux starts with)."
  printf '%s\n' "$canopy_old_bash" >&2
  tmux display-message "$canopy_old_bash" 2>/dev/null
  exit 1
fi

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$CURRENT_DIR/scripts/notification-lib.sh"
# shellcheck disable=SC1091
source "$CURRENT_DIR/scripts/lib.sh"
# shellcheck disable=SC1091
source "$CURRENT_DIR/scripts/config-lib.sh"

# Arguments here are internal tmux format templates or validated plugin options.
# The installation path is literal data, protected from shell and tmux parsing.
plugin_command() {
  local script="$1"; shift
  printf '%s %s' "$(tmux_shell "$CURRENT_DIR/scripts/$script")" "$(shell_join "$@")"
}
plugin_job() {
  local flag="$1"; shift
  printf 'run-shell %s %s' "$flag" "$(tmux_quote "$(plugin_command "$@")")"
}

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
# Read every setting, Canopy's ownership records, and the options it may own
# in two tmux calls (see canopy_load_state); unset settings read as empty.
settings=(key focus-key width scope smooth-navigation last-window-key last-session-key transition notifications notification-target
  silence-seconds icon-theme appearance animate resize-mode width-presets mode popup-threshold popup-width popup-height
  alerts alert-events alert-sound alert-detail directory-refresh)
canopy_load_state "${settings[@]/#/@tmux-canopy-}" \
  window:window-status-activity-style window:window-status-bell-style \
  session:activity-action session:bell-action session:silence-action \
  window:monitor-activity window:monitor-bell window:monitor-silence
setting() { printf -v "$1" '%s' "${CANOPY_STATE["@tmux-canopy-$2"]:-}"; }
setting sidebar_key key; setting focus_key focus-key; setting sidebar_width width; setting sidebar_scope scope
setting smooth_navigation smooth-navigation; setting last_window_key last-window-key
setting last_session_key last-session-key
setting sidebar_transition transition; setting notification_sources notifications
setting notification_target notification-target; setting silence_seconds silence-seconds
setting icon_theme icon-theme; setting appearance appearance; setting animate animate
setting resize_mode resize-mode; setting width_presets width-presets
setting sidebar_mode mode; setting popup_threshold popup-threshold
setting popup_width popup-width; setting popup_height popup-height
setting alerts alerts; setting alert_events alert-events
setting alert_sound alert-sound; setting alert_detail alert-detail
setting directory_refresh directory-refresh

# Free-form settings take a default when unset.
: "${sidebar_key:=T}"
: "${focus_key:=M-t}"
: "${last_window_key:=Tab}"
: "${last_session_key:=M-s}"
: "${smooth_navigation:=on}"
: "${notification_sources:=activity,bell}"
: "${width_presets:=30,42,48}"
: "${appearance:=default}"
: "${alert_events:=agents}"

# The others name their default first, then what else they accept. Anything
# else, like an unset setting, gets the default.
declare sidebar_mode popup_threshold popup_width popup_height sidebar_width sidebar_scope \
  sidebar_transition silence_seconds notification_target resize_mode animate alerts alert_detail icon_theme \
  directory_refresh
choose sidebar_mode sidebar popup auto
number popup_threshold 100
size popup_width 85%
size popup_height 80%
size sidebar_width 42
choose sidebar_scope global window
choose sidebar_transition slot move
number silence_seconds 30
choose notification_target sidebar status both
choose resize_mode live staged preset
choose animate on off
choose alerts off desktop tmux both
choose alert_detail brief full
choose directory_refresh off on
# tmux cannot inspect the font selected by each attached terminal client, and
# a Nerd Font installed on the server is not evidence that its glyphs render,
# so auto means unicode.
choose icon_theme unicode nerdfont ascii
# A macOS or freedesktop sound name, passed to the notifier as one argument.
[[ "$alert_sound" =~ ^[A-Za-z0-9._-]+$ ]] || alert_sound=off
# quiet, the tmux-ordered tree, is the default; folders keeps the directory-
# grouped tree (places, its internal name, and classic are still accepted).
case "$appearance" in
  folders|places) appearance=places ;;
  ascii) appearance=quiet; icon_theme=ascii ;;
  classic) appearance=classic ;; # Preserve explicitly configured older setups.
  *) appearance=quiet ;;
esac
# Keep the known event names, in a fixed order; all means every one.
[[ ",$alert_events," != *,all,* ]] || alert_events=agents,bell,silence,activity
events=''
for alert_event in agents bell silence activity; do
  [[ ",${alert_events// /}," != *",$alert_event,"* ]] || events+="${events:+,}$alert_event"
done
alert_events=$events
# Lifecycle reporters read the agents' share in a tmux call they already make.
agent_alerts=off
[[ ",$alert_events," != *,agents,* ]] || agent_alerts=$alerts

sidebar_notification_sources="$notification_sources"
if [[ "$notification_target" == 'status' ]]; then
  sidebar_notification_sources=none
fi

canopy_queue set-option -gq @tmux_canopy_notifications "$sidebar_notification_sources"
canopy_queue set-option -gq @tmux_canopy_notification_target "$notification_target"
canopy_queue set-option -gq @tmux_canopy_icon_theme "$icon_theme"
canopy_queue set-option -gq @tmux_canopy_appearance "$appearance"
canopy_queue set-option -gq @tmux_canopy_animate "$animate"
canopy_queue set-option -gq @tmux_canopy_resize_mode "$resize_mode"
canopy_queue set-option -gq @tmux_canopy_width_presets "$width_presets"
canopy_queue set-option -gq @tmux_canopy_mode "$sidebar_mode"
canopy_queue set-option -gq @tmux_canopy_popup_threshold "$popup_threshold"
canopy_queue set-option -gq @tmux_canopy_popup_width "$popup_width"
canopy_queue set-option -gq @tmux_canopy_popup_height "$popup_height"
# Lifecycle reporters read this in a tmux call they already make.
canopy_queue set-option -gq @tmux_canopy_alerts "$alerts"
canopy_queue set-option -gq @tmux_canopy_alert_events "$alert_events"
canopy_queue set-option -gq @tmux_canopy_agent_alerts "$agent_alerts"
canopy_queue set-option -gq @tmux_canopy_alert_sound "$alert_sound"
canopy_queue set-option -gq @tmux_canopy_alert_detail "$alert_detail"
# Normalize the user-facing opt-in; the helper reads this exact name.
canopy_queue set-option -gq @tmux-canopy-directory-refresh "$directory_refresh"


# ---------------------------------------------------------------------------
# Key bindings
# ---------------------------------------------------------------------------
canopy_bind prefix "$sidebar_key" run-shell \
  "$(plugin_command toggle '#{client_tty}' '#{pane_id}' "$sidebar_width" "$sidebar_scope" "$sidebar_key" "$last_window_key" "$sidebar_transition")"

if [[ "$focus_key" != off && "$focus_key" != "$sidebar_key" ]]; then
  canopy_bind prefix "$focus_key" run-shell \
    "$(plugin_command toggle '#{client_tty}' '#{pane_id}' "$sidebar_width" "$sidebar_scope" "$sidebar_key" "$last_window_key" "$sidebar_transition" focus)"
fi

# Leave an existing Alt-s binding alone unless the user explicitly chose it.
if [[ "$last_session_key" != off && "$last_session_key" != "$sidebar_key" &&
      "$last_session_key" != "$focus_key" && "$last_session_key" != "$last_window_key" ]]; then
  existing=${CANOPY_KEYS["prefix"$'\037'"$last_session_key"]:-}
  if [[ -z "$existing" || -n "${CANOPY_STATE[@tmux-canopy-last-session-key]:-}" || "$existing" == *'/scripts/navigate'* ]]; then
    canopy_bind prefix "$last_session_key" run-shell \
      "$(plugin_command navigate '#{client_tty}' last-session "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  fi
fi

# Native next-layout includes every pane, which would shuffle the dock too.
canopy_bind prefix Space run-shell \
  "$(plugin_command content-layout '#{pane_id}' next '#{client_tty}')"

if [[ "$smooth_navigation" != 'off' ]]; then
  canopy_bind prefix n run-shell \
    "$(plugin_command navigate '#{client_tty}' next "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  canopy_bind prefix p run-shell \
    "$(plugin_command navigate '#{client_tty}' previous "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  for window_index in {0..9}; do
    canopy_bind prefix "$window_index" run-shell \
      "$(plugin_command navigate '#{client_tty}' "index:$window_index" "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  done
  if [[ "$last_window_key" != 'off' ]]; then
    canopy_bind prefix "$last_window_key" run-shell \
      "$(plugin_command navigate '#{client_tty}' last "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  fi

  # Switching windows from the status line (a click on a tab, or the wheel)
  # would otherwise show the new window first and move the sidebar in from a
  # follow hook, which makes it blink. Route them through the same transition
  # as the keys above. Only tmux's own bindings are replaced: a binding of the
  # user's is left alone, and a click that is not on a window tab keeps its
  # default action.
  canopy_bind_status() {
    local key="$1" default="$2" current
    shift 2
    current=${CANOPY_KEYS["root"$'\037'"$key"]:-}
    # CANOPY_KEYS holds the whole "bind-key -T root ... KEY command" text.
    if [[ -z "$current" || "$current" == *" $key $default" || "$current" == *'/scripts/navigate'* ]]; then
      canopy_bind root "$key" "$@"
    fi
  }
  canopy_bind_status MouseDown1Status 'switch-client -t =' \
    if-shell -F '#{==:#{mouse_status_range},window}' \
      "$(plugin_job '-t =' navigate '#{client_tty}' 'window:#{session_id}:#{window_id}' "$sidebar_width" "$sidebar_scope" "$sidebar_transition")" \
      'switch-client -t ='
  canopy_bind_status WheelUpStatus 'previous-window' run-shell \
    "$(plugin_command navigate '#{client_tty}' previous "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
  canopy_bind_status WheelDownStatus 'next-window' run-shell \
    "$(plugin_command navigate '#{client_tty}' next "$sidebar_width" "$sidebar_scope" "$sidebar_transition")"
fi

# ---------------------------------------------------------------------------
# Hooks
# ---------------------------------------------------------------------------
# Hooks and command aliases sit at array indexes Canopy owns (9000-9099 and
# 9100-9199), so the user's own and other plugins' are never replaced. Each
# load first clears whatever is at those indexes, then adds what the current
# settings need: a hook a setting no longer wants never outlives it. Hooks on
# one event run in index order, whatever order they are added in here.
canopy_clear_owned_hooks
# Canopy's own commands, typed at prefix-: or run as `tmux canopy-branch`. An
# alias cannot pass an argument to run-shell, so each one toggles; `canopy
# details` and the settings take on and off.
canopy_queue set-option -s 'command-alias[9100]' "canopy-branch=$(plugin_job -b details branch toggle)"
canopy_queue set-option -s 'command-alias[9101]' "canopy-directory=$(plugin_job -b details directory toggle)"

# A hook that runs a Canopy script: event, index, then a tmux condition that
# must hold (empty for none), then plugin_job's arguments. Testing inside tmux
# means events that do not concern Canopy start no shell at all.
canopy_hook() {
  local hook="$1[$2]" condition="$3"
  shift 3
  if [[ -n "$condition" ]]; then
    canopy_queue set-hook -g "$hook" "if-shell -F $(tmux_quote "$condition") $(tmux_quote "$(plugin_job "$@")")"
  else
    canopy_queue set-hook -g "$hook" "$(plugin_job "$@")"
  fi
}
sidebar_pane_event="#{==:#{@tmux_canopy},1}"
any_sidebar_event="#{S:#{W:#{P:#{?#{==:#{@tmux_canopy},1},1,}}}}"

# --- Focus and window switching ---------------------------------------------
# Keep one record per live (terminal, session) pair, newest first. Use the
# hook's client, not client_tty: with linked sessions tmux may format the
# latter against a different attached client. No shell runs to record a visit.
history_option=@tmux_canopy_session_history
# tmux 3.7c supplies hook_client but no hook_session for client events.
# The hook's target session is available on both 3.7c and 3.8.
history_id='#{s/[^0-9]//:session_id}'
canopy_queue set-hook -g 'client-session-changed[9000]' \
  "set-option -gF $history_option '#{hook_client}=#{session_id} #{s|#{hook_client}=.${history_id} ||:$history_option}'"
canopy_queue set-hook -g 'client-detached[9000]' \
  "set-option -gF $history_option '#{s|#{hook_client}=[^ ]+ ||:$history_option}'"
history_id='#{s/[^0-9]//:hook_session}'
canopy_queue set-hook -g 'session-closed[9000]' \
  "set-option -gF $history_option '#{s|[^ ]+=.${history_id} ||:$history_option}'"
# Both scripts have nothing to do without a sidebar (follow and refresh-sidebar
# exit when no pane is one), so with none anywhere no shell starts for a switch.
if [[ "$sidebar_scope" == 'global' ]]; then
  # The sidebar follows its client. Detached new-window resolves to the
  # unchanged live client, hence a no-op.
  for hook in after-select-window after-new-window client-session-changed; do
    canopy_hook "$hook" 9001 "$any_sidebar_event" '' follow '#{client_tty}' '#{pane_id}' "$sidebar_width" "$sidebar_transition"
  done
fi
# Mouse and keyboard changes use the same debounced, state-preserving refresh.
# A structural transition publishes its own settled refresh, so the transitioning
# client's focus hooks start no shell until it clears the flag (or it expires).
transition_free="#{?#{==:#{@tmux_canopy_transitioning_client},#{client_tty}},#{>=:#{T:#{l:%s}},#{@tmux_canopy_transitioning_deadline}},1}"
for focus_hook in after-select-pane after-select-window after-new-window client-session-changed; do
  canopy_hook "$focus_hook" 9004 "#{&&:$any_sidebar_event,$transition_free}" -b refresh-sidebar '#{pane_id}' '#{client_tty}' "$focus_hook" '#{mouse_pane}'
done

# --- Resizing ---------------------------------------------------------------
# Resize hooks fire for every pane on the server; only a sidebar pane's starts
# a job. The claim is evaluated inside tmux's command queue, so intermediate
# columns of a drag start no shell at all: one bounded worker per burst.
resize_now='#{T:#{l:%s}}'
if [[ "$sidebar_transition" == 'slot' && "$resize_mode" == 'live' ]]; then
  # Native drags commit on release (mouse-resize end); gate them out here.
  sync_free="#{||:#{!:#{@tmux_canopy_sync_pending}},#{<:#{@tmux_canopy_sync_deadline},$resize_now}}"
  sync_gate="#{&&:#{&&:$sidebar_pane_event,#{!=:#{@tmux_canopy_drag_native},1}},$sync_free}"
  sync_body="set-option -pqF @tmux_canopy_sync_pending $(tmux_quote "$resize_now") ; set-option -pqF @tmux_canopy_sync_deadline $(tmux_quote "#{e|+:$resize_now,2}") ; $(plugin_job -b sync-width '#{pane_id}')"
  canopy_queue set-hook -g 'after-resize-pane[9001]' \
    "if-shell -F $(tmux_quote "$sync_gate") $(tmux_quote "$sync_body")"
fi
# Right-edge marks are padded to the sidebar width at render time. One reload
# after the width settles, not a tree rebuild on every column of a drag.
edge_free="#{||:#{!:#{@tmux_canopy_edge_pending}},#{<:#{@tmux_canopy_edge_deadline},$resize_now}}"
edge_body="set-option -pqF @tmux_canopy_edge_pending $(tmux_quote "$resize_now") ; set-option -pqF @tmux_canopy_edge_deadline $(tmux_quote "#{e|+:$resize_now,2}") ; $(plugin_job -b edge-refresh '#{pane_id}' '#{pane_width}')"
canopy_queue set-hook -g 'after-resize-pane[9006]' \
  "if-shell -F $(tmux_quote "#{&&:$sidebar_pane_event,$edge_free}") $(tmux_quote "$edge_body")"
for hook in client-resized after-resize-window; do
  canopy_hook "$hook" 9003 '' -b responsive-width
done
# A staged drag leaves the physical border in place, so subsequent events
# arrive over panes as well as borders. A temporary key table handles those
# events without replacing the user's normal pane-selection/copy bindings.
resize_table=tmux-canopy-resize
for event in MouseDrag1Pane MouseDrag1Border MouseDrag1Status; do
  canopy_queue bind-key -T "$resize_table" "$event" \
    if-shell -F '#{==:#{@tmux_canopy_drag_native},1}' \
    "resize-pane -M ; switch-client -T $resize_table" "switch-client -T $resize_table"
done
# mouse_x is pane-relative and empty on a border. Convert valid release
# coordinates to window columns before passing them to the resize helper.
release_x='#{?#{!=:#{mouse_x},},#{e|+:#{mouse_x},#{pane_left}},}'
for event in MouseDragEnd1Pane MouseDragEnd1Border MouseDragEnd1Status MouseUp1Pane MouseUp1Border MouseUp1Status; do
  canopy_queue bind-key -T "$resize_table" "$event" run-shell \
    "$(plugin_command mouse-resize end '#{@tmux_canopy_staged_sidebar}' '#{window_id}' "$release_x" "$resize_mode")"
done
# tmux can classify motion outside the original pane as an unnamed mouse
# event. Keep waiting for release; ordinary keyboard input cancels the drag.
canopy_queue bind-key -T "$resize_table" Any if-shell -F '#{mouse_pane}' \
  "switch-client -T $resize_table" "$(plugin_job '' mouse-resize clear)"
canopy_bind root MouseDown1Border \
  if-shell -F '1' \
    "$(plugin_job '' mouse-resize start '#{mouse_pane}' '#{window_id}' '#{mouse_x}' "$resize_mode") ; if-shell -F '#{==:#{@tmux_canopy_drag_native},1}' 'select-pane -M' ; if-shell -F '#{@tmux_canopy_staged_sidebar}' 'switch-client -T $resize_table' 'select-pane -M'" \
    ''
canopy_bind root MouseDrag1Border \
  if-shell -F '#{@tmux_canopy_staged_sidebar}' '' 'resize-pane -M'
canopy_bind root MouseDragEnd1Border \
  if-shell -F '#{@tmux_canopy_staged_sidebar}' \
    "$(plugin_job '' mouse-resize end '#{@tmux_canopy_staged_sidebar}' '#{window_id}' '#{mouse_x}' "$resize_mode")" \
    ''

# --- Window and pane lifecycle ----------------------------------------------
# Native exits do not run after-kill-pane. Layout notifications cover exits,
# kills and moving the last content pane out. Gate in tmux: ordinary resizing
# and windows with live OR retained-dead content start no lifecycle worker.
# Hook default context can be the foreground window, even for a background
# exit. Resolve hook_window through native loops; vanished windows simply do
# not match. Only the matching window evaluates its pane inventory.
empty_event="#{S:#{W:#{?#{==:#{window_id},#{hook_window}},#{?$(sidebar_empty_window_condition),1,},}}}"
canopy_hook window-layout-changed 9005 "$empty_event" -b reap-empty
canopy_hook window-unlinked 9005 '' -b reap-empty
# Balance only when multiple content panes become one. Native resizing also
# emits layout changes; restoring the saved width then races its persistence.
dock_window="#{!=:#{P:#{?#{||:#{==:#{@tmux_canopy},1},#{==:#{@tmux_canopy_slot},1}},1,}},}"
balance_window_event="#{S:#{W:#{?#{&&:#{==:#{window_id},#{hook_window}},$dock_window},1,}}}"
balance_event="#{S:#{W:#{?#{==:#{window_id},#{hook_window}},#{?#{&&:#{==:$CANOPY_CONTENT_FORMAT,1},#{m:11*,#{@tmux_canopy_content_shape}}},1,},}}}"
balance_update="set-option -wF -t '#{hook_window}' @tmux_canopy_content_shape '#{l:$CANOPY_CONTENT_FORMAT}'"
balance_body="if-shell -F $(tmux_quote "$balance_event") $(tmux_quote "$(plugin_job -b balance-window '#{hook_window}')") ; run-shell -C $(tmux_quote "$balance_update")"
canopy_queue set-hook -g 'window-layout-changed[9007]' \
  "if-shell -F $(tmux_quote "$balance_window_event") $(tmux_quote "$balance_body")"
# Initialize existing docks on reload; new docks and slots publish their own
# shape. Linked windows may repeat the same idempotent native setter.
balance_initial="#{S:#{W:#{?$dock_window,set-option -w -t #{window_id} @tmux_canopy_content_shape '$CANOPY_CONTENT_FORMAT' ; ,}}}"
canopy_queue if-shell -F "$any_sidebar_event" "run-shell -C $(tmux_quote "$balance_initial")"
canopy_hook after-kill-pane 9003 '' -b cleanup refresh
# Native and Canopy splits must repaint the tree immediately; waiting for a
# later select-pane leaves the new pane missing until focus moves again.
# Run synchronously so a slot split still sees the navigation transition guard
# and skips the reload (background -b can outlive the guard). With no sidebar
# anywhere on the server there is nothing to repaint.
canopy_hook after-split-window 9003 "$any_sidebar_event" '' cleanup split
for hook in after-rename-session after-rename-window; do
  canopy_hook "$hook" 9003 '' -b cleanup refresh
done
# client_tty may already resolve to a surviving client after a detach.
canopy_hook client-detached 9003 '' -b cleanup client '#{hook_client}'
# Sidebars left without their terminal, by a detach Canopy did not see, close
# when a terminal attaches. With no sidebar anywhere, no job starts.
canopy_hook client-attached 9003 "$any_sidebar_event" -b cleanup orphans
# tmux 3.8+ monitors pane command changes. Ignore sidebar and slot panes, and
# start no worker when no sidebar exists anywhere on the server.
content_command_format='#{?#{||:#{==:#{@tmux_canopy},1},#{==:#{@tmux_canopy_slot},1}},,#{pane_current_command}}'
# set-hook's -B takes the name:what:format argument, so it cannot be bundled
# with other flags: "-Bgu" made tmux read "gu" as the subscription ("invalid
# subscription: gu") and "-B -g" made it read "-g" ("too many arguments"), so
# this monitor never installed. With -B the single remaining operand is the
# command; the hook name comes from the name field. -u keys on that name
# alone, so one unset covers any previously registered format.
tmux set-hook -gu -B '@tmux_canopy_command:%*:#{pane_current_command}' 2>/dev/null || true
tmux set-hook -g -B "@tmux_canopy_command:%*:$content_command_format" \
  "if-shell -F $(tmux_quote "$any_sidebar_event") $(tmux_quote "$(plugin_job -b agent-refresh)")" 2>/dev/null || true

# --- Alerts and notifications -----------------------------------------------
# Canopy turns on the tmux monitoring its notices need, keeping what the
# user's status line shows (see canopy_owned_option).
for alert_source in activity bell; do
  style=''
  if [[ "$notification_sources" != none && "$notification_target" == sidebar ]]; then style=default; fi
  canopy_owned_option window "window-status-${alert_source}-style" "$style"
done
for alert_source in activity bell silence; do
  action_value=''
  if [[ "$notification_target" != sidebar && ( ",$notification_sources," == *,"$alert_source",* || ",$notification_sources," == *,all,* ) ]]; then
    action_value=other
  fi
  canopy_owned_option session "$alert_source-action" "$action_value"
done

for provider in activity bell silence; do
  monitor_value=''
  if [[ ",$notification_sources," == *,"$provider",* || ",$notification_sources," == *,all,* ]]; then
    monitor_value=on
    [[ "$provider" != silence ]] || monitor_value="$silence_seconds"
  fi
  canopy_owned_option window "monitor-$provider" "$monitor_value"
done
sidebar_notices=0
[[ "$notification_sources" == 'none' || "$notification_target" == 'status' ]] || sidebar_notices=1
# A tmux alert hook serves sidebar badges, desktop or tmux alerts, or both.
for source in activity bell silence; do
  if ((sidebar_notices)) || [[ "$alerts" != off && ",$alert_events," == *",$source,"* ]]; then
    canopy_hook "alert-${source}" 9002 '' -b notify set '#{window_id}' '#{pane_id}' "$source"
  fi
done
# Looking at a window clears its notices.
if ((sidebar_notices)); then
  clear_request="$(notification_clear_command "$CURRENT_DIR/scripts/notify" '#{client_tty}' '#{window_id}')"
  for hook in after-select-window after-select-pane client-session-changed; do
    canopy_queue set-hook -g "${hook}[9002]" "$clear_request"
  done
fi

# The legacy compatibility entrypoint is also a *.tmux file. TPM executes
# both; this marker lets that entrypoint avoid a duplicate load.
canopy_queue set-option -gq @tmux_canopy_loaded_path "$CURRENT_DIR"
# Write everything queued above, record new bindings, restore unused ones.
canopy_load_finish
