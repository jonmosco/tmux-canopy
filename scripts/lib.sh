#!/usr/bin/env bash
# shellcheck disable=SC1091
source "${BASH_SOURCE[0]%/*}/launch-lib.sh"

# One character per content pane, including retained dead panes.
CANOPY_CONTENT_FORMAT='#{P:#{?#{||:#{==:#{@tmux_canopy},1},#{==:#{@tmux_canopy_slot},1}},,1}}'

sidebar_client_key() {
  canopy_client_key "${1:-}"
  printf '%s\n' "$CANOPY_KEY"
}

sidebar_transition_option() {
  canopy_client_key "${1:-}"
  printf '@tmux_canopy_transition_%s\n' "$CANOPY_KEY"
}

set_popup_active() {
  canopy_client_key "${1:-}"
  tmux set-option -gq "@tmux_canopy_popup_$CANOPY_KEY" 1
}

clear_popup_active() {
  canopy_client_key "${1:-}"
  tmux set-option -gu "@tmux_canopy_popup_$CANOPY_KEY" 2>/dev/null || true
}

popup_active() {
  canopy_client_key "${1:-}"
  [[ "$(tmux show-option -gqv "@tmux_canopy_popup_$CANOPY_KEY" 2>/dev/null || true)" == '1' ]]
}

sidebar_transition_active() {
  canopy_client_key "${1:-}"
  [[ "$(tmux show-option -gqv "@tmux_canopy_transition_$CANOPY_KEY" 2>/dev/null || true)" == '1' ]]
}

client_pane() {
  local client="${1:-}"
  [[ -n "$client" ]] || return 1
  tmux list-clients -F '#{client_tty}|#{pane_id}' 2>/dev/null |
    awk -F '|' -v client="$client" '$1 == client { print $2; exit }'
}

# Keep only live IDs; names can change or be reused between visits.
canopy_session_history() {
  local client="$1" kind a b history='' item id
  local -a visits=()
  local -A live=()
  CANOPY_SESSION='' CANOPY_RECENT=() CANOPY_SWITCH_THEME=''
  while IFS='|' read -r kind a b; do
    case "$kind" in
      C) if [[ "$a" == "$client" ]]; then CANOPY_SESSION=$b; fi ;;
      S) live[$a]=1 ;;
      H)
        # shellcheck disable=SC2034 # quick-switch reads the theme in this batch.
        CANOPY_SWITCH_THEME=$a; history=$b ;;
    esac
  done < <(tmux list-clients -F 'C|#{client_tty}|#{session_id}' \; \
    list-sessions -F 'S|#{session_id}' \; \
    display-message -p 'H|#{@tmux-canopy-theme}|#{@tmux_canopy_session_history}' 2>/dev/null)
  # shellcheck disable=SC2034 # Also supplies the final-session deletion guard.
  CANOPY_SESSION_COUNT=${#live[@]}
  [[ -n "$CANOPY_SESSION" ]] || return 0
  read -ra visits <<< "$history"
  for item in "${visits[@]}"; do
    [[ "$item" == "$client="* ]] || continue
    id=${item#*=}
    [[ "$id" =~ ^\$[0-9]+$ && "$id" != "$CANOPY_SESSION" && -n "${live[$id]:-}" ]] || continue
    CANOPY_RECENT+=("$id")
    unset 'live[$id]'
  done
}

sidebar_rows() {
  tmux list-panes -a \
    -F $'#{pane_id}\t#{@tmux_canopy}\t#{@tmux_canopy_client}' \
    2>/dev/null
}

sidebar_for_client() {
  local client="${1:-}" cache_option cached pane
  canopy_client_key "$client"
  cache_option="@tmux_canopy_client_$CANOPY_KEY"
  cached="$(tmux show-option -gqv "$cache_option" 2>/dev/null || true)"

  if [[ "$cached" =~ ^%[0-9]+$ ]] \
    && [[ "$(tmux display-message -p -t "$cached" '#{@tmux_canopy}|#{@tmux_canopy_client}' 2>/dev/null || true)" == "1|$client" ]]; then
    printf '%s\n' "$cached"
    return 0
  fi

  pane="$(sidebar_rows |
    awk -F '\t' -v client="$client" '
      $2 == "1" && $3 == client { print $1; exit }
    ')"
  if [[ -n "$pane" ]]; then
    tmux set-option -gq "$cache_option" "$pane"
    printf '%s\n' "$pane"
  elif [[ -n "$cached" ]]; then
    tmux set-option -gu "$cache_option" 2>/dev/null || true
  fi
}

cache_sidebar_for_client() {
  canopy_client_key "${1:-}"
  tmux set-option -gq "@tmux_canopy_client_$CANOPY_KEY" "${2:-}"
}

clear_sidebar_cache() {
  canopy_client_key "${1:-}"
  tmux set-option -gu "@tmux_canopy_client_$CANOPY_KEY" 2>/dev/null || true
}

# Only opening/closing docks uses this claim; popup lifetimes and refreshes do
# not contend with it. A PID plus its start time recovers even a SIGKILLed
# opener without expiring a slow but still-live launch.
claim_sidebar_dock() {
  local started observed holder live state body condition
  started="$(LC_ALL=C ps -p "$$" -o lstart= 2>/dev/null)" || return 1
  read -r started <<< "$started"
  [[ -n "$started" ]] || return 1
  CANOPY_DOCK_CLAIM="$$.$RANDOM|$started"
  body="set-option -gq @tmux_canopy_dock_opening $(tmux_quote "$CANOPY_DOCK_CLAIM") ; display-message -p $(tmux_quote "$CANOPY_DOCK_CLAIM")"
  observed="$(tmux if-shell -F '#{!:#{@tmux_canopy_dock_opening}}' "$body" \
    "display-message -p '#{@tmux_canopy_dock_opening}'" 2>/dev/null)" || return 1
  [[ "$observed" != "$CANOPY_DOCK_CLAIM" ]] || return 0
  if [[ "$observed" =~ ^([1-9][0-9]*)\.[0-9]+\|(.+)$ ]]; then
    holder="${BASH_REMATCH[1]}" started="${BASH_REMATCH[2]}"
    live="$(LC_ALL=C ps -p "$holder" -o stat= -o lstart= 2>/dev/null || true)"
    read -r state live <<< "$live"
    [[ "$state" == Z* || "$state" == X* || "$live" != "$started" ]] || return 1
  fi
  # Compare-and-swap inside tmux: another contender may already have replaced
  # the dead claim while this shell checked its process identity.
  condition="#{==:#{@tmux_canopy_dock_opening},$observed}"
  observed="$(tmux if-shell -F "$condition" "$body" \
    "display-message -p '#{@tmux_canopy_dock_opening}'" 2>/dev/null)" || return 1
  [[ "$observed" == "$CANOPY_DOCK_CLAIM" ]]
}

release_sidebar_dock() {
  [[ -n "${CANOPY_DOCK_CLAIM:-}" ]] || return 0
  tmux if-shell -F "#{==:#{@tmux_canopy_dock_opening},$CANOPY_DOCK_CLAIM}" \
    'set-option -gu @tmux_canopy_dock_opening' 2>/dev/null || true
  CANOPY_DOCK_CLAIM=''
}

live_sidebar_docks() {
  # The launch marker covers the interval between split-window and ownership
  # publication, including an opener killed immediately after the split.
  tmux list-panes -a \
    -f '#{&&:#{!=:#{pane_dead},1},#{||:#{==:#{@tmux_canopy},1},#{m:*tmux-canopy-dock:*,#{pane_start_command}}}}' \
    -F '#{pane_id}|#{@tmux_canopy}|#{@tmux_canopy_client}' 2>/dev/null
}

publish_sidebar_dock() {
  local pane="$1" owner="$2" target="$3" position="$4" restore_zoom="${5:-}" body
  # Either the opener or its pane may arrive first. Publish once, and never
  # overwrite a target already updated by an owner's navigation hook.
  body="set-option -p -t $pane @tmux_canopy_client $(tmux_quote "$owner")"
  body+=" ; set-option -p -t $pane @tmux_canopy_target $(tmux_quote "$target")"
  body+=" ; set-option -p -t $pane @tmux_canopy_position $(tmux_quote "$position")"
  body+=" ; set-option -p -t $pane @tmux_canopy_restore_zoom_pane $(tmux_quote "$restore_zoom")"
  body+=" ; set-option -p -t $pane @tmux_canopy 1"
  body+=" ; set-option -wF -t $pane @tmux_canopy_content_shape $(tmux_quote "$CANOPY_CONTENT_FORMAT")"
  tmux if-shell -F -t "$pane" '#{!=:#{@tmux_canopy},1}' "$body"
}

pane_exists() {
  local pane_id="${1:-}"
  [[ -n "$pane_id" ]] || return 1
  tmux list-panes -a -F '#{pane_id}' 2>/dev/null | grep -Fqx -- "$pane_id"
}

signal_sidebar_group() {
  local pane_pid="${1:-}"
  if [[ "$pane_pid" =~ ^[1-9][0-9]*$ ]]; then
    kill -TERM -- "-$pane_pid" 2>/dev/null || true
  fi
}

close_sidebar_pane() {
  local pane_id="${1:-}" pane_pid
  [[ "$pane_id" =~ ^%[0-9]+$ ]] || return 1
  # tmux closes the PTY on kill-pane, but a newly launched fzf can keep its
  # process group alive without a terminal. Stop the pane's group first.
  pane_pid="$(tmux display-message -p -t "$pane_id" '#{pane_pid}' 2>/dev/null || true)"
  signal_sidebar_group "$pane_pid"
  tmux kill-pane -t "$pane_id"
}

ensure_slot_for_window() {
  local window_id="${1:-}" target_pane="${2:-}" width="${3:-42}"
  local slot_pane slot_width row position="${5:-left}"
  local -a placement=(-b)
  [[ "$position" != right ]] || placement=()
  # A caller holding the navigation lock may supply an already-read slot
  # record (including an empty record) to avoid querying the window twice.
  if (($# >= 4)); then
    row="$4"
  else
    row="$(tmux list-panes -t "$window_id" -f '#{==:#{@tmux_canopy_slot},1}' -F '#{pane_id}|#{pane_width}' 2>/dev/null)"
  fi
  IFS='|' read -r slot_pane slot_width <<< "$row"
  if [[ -n "$slot_pane" ]]; then
    if [[ "$width" =~ ^[1-9][0-9]*$ && "$slot_width" != "$width" ]]; then
      tmux resize-pane -t "$slot_pane" -x "$width" 2>/dev/null || true
    fi
    printf '%s\n' "$slot_pane"
    return 0
  fi
  [[ -n "$target_pane" ]] || return 1

  # Native empty panes need no placeholder process or shell startup. In
  # particular, macOS sleep rejects the GNU-style infinity argument.
  slot_pane="$(tmux split-window -d -h "${placement[@]}" -f -l "$width" -t "$target_pane" -P -F '#{pane_id}' '')"
  [[ -n "$slot_pane" ]] || return 1
  tmux set-option -p -t "$slot_pane" @tmux_canopy_slot 1 \; \
    set-option -p -t "$slot_pane" @tmux_canopy_position "$position" \; \
    set-option -p -t "$slot_pane" allow-set-title off \; \
    select-pane -t "$slot_pane" -T 'tmux-canopy-slot' \; \
    set-option -wF -t "$slot_pane" @tmux_canopy_content_shape "$CANOPY_CONTENT_FORMAT" 2>/dev/null || return 1
  printf '%s\n' "$slot_pane"
}

cleanup_sidebar_slots() {
  local slot_pane
  while IFS= read -r slot_pane; do
    if [[ -n "$slot_pane" ]]; then
      tmux kill-pane -t "$slot_pane" 2>/dev/null || true
    fi
  done < <(tmux list-panes -a -F $'#{pane_id}\t#{@tmux_canopy_slot}' 2>/dev/null |
    awk -F '\t' '$2 == "1" { print $1 }')
}

sync_sidebar_slots() {
  local requested="${1:-}" minimum="${2:-24}" maximum="${3:-0}" min_content="${4:-40}" slot_pane current total width
  [[ "$requested" =~ ^[1-9][0-9]*%?$ ]] || return 1
  while IFS='|' read -r slot_pane current total; do
    [[ -n "$slot_pane" ]] || continue
    width="$(clamp_sidebar_width_for_total "$total" "$requested" "$minimum" "$maximum" "$min_content")" || continue
    [[ "$current" == "$width" ]] && continue
    tmux resize-pane -t "$slot_pane" -x "$width" 2>/dev/null || true
  done < <(tmux list-panes -a -f '#{==:#{@tmux_canopy_slot},1}' \
    -F '#{pane_id}|#{pane_width}|#{window_width}' 2>/dev/null)
}

cleanup_slots_if_no_sidebars() {
  local excluding="${1:-}" remaining
  remaining="$(tmux list-panes -a -F $'#{pane_id}\t#{@tmux_canopy}' 2>/dev/null |
    awk -F '\t' -v excluding="$excluding" '$2 == "1" && $1 != excluding { count++ } END { print count + 0 }')"
  ((remaining == 0)) && cleanup_sidebar_slots
}

# Dead regular panes (remain-on-exit) still count as content. Only our internal
# dock/slot panes may be removed to finish a window's normal lifetime.
sidebar_empty_window_condition() {
  printf '%s' '#{&&:#{window_panes},#{==:#{P:#{?#{||:#{==:#{@tmux_canopy},1},#{==:#{@tmux_canopy_slot},1}},,1}},}}'
}

content_pane_for_window() {
  local window_id="${1:-}"
  [[ -n "$window_id" ]] || return 1
  tmux list-panes -t "$window_id" -F $'#{pane_id}\t#{@tmux_canopy}\t#{@tmux_canopy_slot}\t#{pane_active}\t#{pane_last}' 2>/dev/null |
    awk -F '\t' '
      $2 != "1" && $3 != "1" && $4 == "1" { print $1; found = 1; exit }
      $2 != "1" && $3 != "1" && $5 == "1" { last = $1 }
      $2 != "1" && $3 != "1" && first == "" { first = $1 }
      END { if (!found && first != "") print (last != "" ? last : first) }
    '
}

pane_window() {
  local pane_id="${1:-}"
  [[ -n "$pane_id" ]] || return 1
  tmux display-message -p -t "$pane_id" '#{window_id}' 2>/dev/null
}

clamp_sidebar_width() {
  local target_pane="${1:-}" requested="${2:-42}" minimum="${3:-24}" maximum="${4:-0}" min_content="${5:-40}"
  local total
  [[ -n "$target_pane" ]] || return 1
  total="$(tmux display-message -p -t "$target_pane" '#{window_width}' 2>/dev/null || true)"
  clamp_sidebar_width_for_total "$total" "$requested" "$minimum" "$maximum" "$min_content"
}

clamp_sidebar_width_for_total() {
  local total="${1:-}" requested="${2:-42}" minimum="${3:-24}" maximum="${4:-0}" min_content="${5:-40}"
  # A zero maximum leaves only the minimum-content constraint.
  local desired available
  [[ "$total" =~ ^[1-9][0-9]*$ ]] || return 1
  [[ "$minimum" =~ ^[1-9][0-9]*$ ]] || minimum=24
  [[ "$maximum" =~ ^(0|[1-9][0-9]*)$ ]] || maximum=0
  [[ "$min_content" =~ ^[1-9][0-9]*$ ]] || min_content=40
  ((maximum > 0 && maximum < minimum)) && maximum="$minimum"

  if [[ "$requested" =~ ^([1-9][0-9]?)%$ ]]; then
    desired=$((total * BASH_REMATCH[1] / 100))
  elif [[ "$requested" =~ ^[1-9][0-9]*$ ]]; then
    desired="$requested"
  else
    desired=42
  fi

  ((desired < minimum)) && desired="$minimum"
  ((maximum > 0 && desired > maximum)) && desired="$maximum"
  available=$((total - min_content - 1))
  ((available < minimum)) && return 1
  ((desired > available)) && desired="$available"
  printf '%s\n' "$desired"
}

# Native command-queue equivalent of clamp_sidebar_width_for_total. Evaluate
# against the destination *after* tmux's automatic window sizing, not a stale
# shell snapshot. Inputs are strictly numeric or percentage configuration.
sidebar_width_expression() {
  local requested="${1:-42}" minimum="${2:-24}" maximum="${3:-0}" min_content="${4:-40}" desired available
  [[ "$minimum" =~ ^[1-9][0-9]*$ ]] || minimum=24
  [[ "$maximum" =~ ^(0|[1-9][0-9]*)$ ]] || maximum=0
  [[ "$min_content" =~ ^[1-9][0-9]*$ ]] || min_content=40
  ((maximum == 0 || maximum >= minimum)) || maximum="$minimum"
  if [[ "$requested" =~ ^([1-9][0-9]?)%$ ]]; then
    desired="#{e|/:#{e|*:#{window_width},${BASH_REMATCH[1]}},100}"
  elif [[ "$requested" =~ ^[1-9][0-9]*$ ]]; then desired="$requested"
  else desired=42
  fi
  desired="#{?#{e|<:$desired,$minimum},$minimum,$desired}"
  if ((maximum > 0)); then desired="#{?#{e|>:$desired,$maximum},$maximum,$desired}"; fi
  available="#{e|-:#{window_width},$((min_content+1))}"
  # shellcheck disable=SC2034 # Output variables consumed by navigation.sh.
  SIDEBAR_WIDTH_FORMAT="#{?#{e|>:$desired,$available},$available,$desired}"
  # shellcheck disable=SC2034
  SIDEBAR_WIDTH_FITS_FORMAT="#{e|>=:#{window_width},$((minimum+min_content+1))}"
}

refresh_sidebars() {
  local pane client
  while IFS=$'\t' read -r pane client; do
    [[ -n "$pane" ]] || continue
    # Slot creation during a guarded window transition must not flash a
    # mid-swap tree reload; the settled focus refresh publishes afterward.
    if [[ -n "$client" ]] && sidebar_transition_active "$client"; then
      continue
    fi
    tmux send-keys -t "$pane" C-r 2>/dev/null || true
  done < <(tmux list-panes -a -f '#{==:#{@tmux_canopy},1}' \
    -F $'#{pane_id}\t#{@tmux_canopy_client}' 2>/dev/null)
}
