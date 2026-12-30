#!/usr/bin/env bash
# Source once: several libraries load this file, and running the setup twice
# would reset CANOPY_KEY and its memo table.
if [[ -n "${CANOPY_LAUNCH_LIB_LOADED:-}" ]]; then return 0; fi
CANOPY_LAUNCH_LIB_LOADED=1
CANOPY_LIB_DIR="${BASH_SOURCE[0]%/*}"

# Keys unbound while search input is active so normal-mode actions cannot fire
# as query text. Popup mode also unbinds q; callers add that separately.
# shellcheck disable=SC2034 # Read by sidebar-action and ui-options.
CANOPY_SEARCH_UNBIND='F,f,g,h,H,A,i,j,k,l,L,m,c,r,x,u,U,w,a,p,P,1,2,3,4,[,],s,v,t,S,N,n,z,b,>,?'

# Quoting for two distinct interpreters: POSIX shell argv and tmux command text.
shell_join() {
  local argument separator=''
  for argument in "$@"; do
    printf "%s'%s'" "$separator" "${argument//\'/\'\\\'\'}"
    separator=' '
  done
}

tmux_quote() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//\$/\\\$}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\r'/\\r}"
  value="${value//$'\t'/\\t}"
  printf '"%s"' "$value"
}

# POSIX cksum of a client name, computed in-shell: per-client option names are
# keyed by it on every refresh, and printf|cksum|awk costs three processes.
# The result is left in CANOPY_KEY (no subshell) and memoized per process.
# This file must still load under Bash 3.2 to report the version failure, so
# the associative memo exists only on Bash 4+.
CANOPY_KEY=''
canopy_key_memo=0
if ((BASH_VERSINFO[0] >= 4)); then
  declare -gA CANOPY_KEY_CACHE=()
  canopy_key_memo=1
fi
canopy_client_key() {
  local value="${1:-}"
  if ((canopy_key_memo)) && [[ -n "${CANOPY_KEY_CACHE[x$value]+set}" ]]; then
    CANOPY_KEY=${CANOPY_KEY_CACHE[x$value]}
    return 0
  fi
  local LC_ALL=C crc=0 length i byte bit
  length=${#value}
  for ((i = 0; i < length; i++)); do
    printf -v byte '%d' "'${value:i:1}"
    ((byte &= 255, crc ^= byte << 24))
    for ((bit = 0; bit < 8; bit++)); do
      ((crc = crc & 0x80000000 ? ((crc << 1) ^ 0x04C11DB7) & 0xFFFFFFFF : (crc << 1) & 0xFFFFFFFF))
    done
  done
  # cksum appends the length, least significant byte first.
  for ((; length > 0; length >>= 8)); do
    ((crc ^= (length & 255) << 24))
    for ((bit = 0; bit < 8; bit++)); do
      ((crc = crc & 0x80000000 ? ((crc << 1) ^ 0x04C11DB7) & 0xFFFFFFFF : (crc << 1) & 0xFFFFFFFF))
    done
  done
  CANOPY_KEY=$((~crc & 0xFFFFFFFF))
  if ((canopy_key_memo)); then CANOPY_KEY_CACHE[x$value]=$CANOPY_KEY; fi
}

# Per-client agent awareness. Unset means the global @tmux-canopy-agents default.
canopy_agents_client() {
  if [[ -n "${TMUX_CANOPY_CLIENT:-}" ]]; then
    printf '%s' "$TMUX_CANOPY_CLIENT"
    return
  fi
  if [[ -n "${TMUX_CANOPY_RENDER_CLIENT:-}" ]]; then
    printf '%s' "$TMUX_CANOPY_RENDER_CLIENT"
    return
  fi
  if [[ "${TMUX_PANE:-}" =~ ^%[0-9]+$ ]]; then
    tmux show-option -pqv -t "$TMUX_PANE" @tmux_canopy_client 2>/dev/null || true
  fi
}
canopy_agents_option() {
  local client="${1:-}"
  [[ -n "$client" ]] || client="$(canopy_agents_client)"
  [[ -n "$client" ]] || return 0
  canopy_client_key "$client"
  printf '@tmux_canopy_agents_%s' "$CANOPY_KEY"
}
# A tmux format that expands to the client's effective setting: its saved
# on/off choice, else the global default. Lets callers fold the lookup into a
# tmux call they already make.
canopy_agents_format() {
  local client="${1:-}" option
  [[ -n "$client" ]] || { printf '#{@tmux-canopy-agents}'; return 0; }
  canopy_client_key "$client"
  option="@tmux_canopy_agents_$CANOPY_KEY"
  printf '#{?#{==:#{%s},on},on,#{?#{==:#{%s},off},off,#{@tmux-canopy-agents}}}' "$option" "$option"
}
canopy_agents_enabled() {
  local client="${1:-}"
  [[ -n "$client" ]] || client="$(canopy_agents_client)"
  [[ "$(tmux display-message -p "$(canopy_agents_format "$client")" 2>/dev/null || true)" == on ]]
}
# Drawer mode: legacy "codex" is the same as "agent"; "agents" lists all agents;
# "ssh" lists active SSH client panes grouped by destination host.
canopy_preview_is_inspector() {
  [[ "$1" == agent || "$1" == codex ]]
}
canopy_preview_is_agent_list() {
  [[ "$1" == agents ]]
}
canopy_preview_is_ssh_list() {
  [[ "$1" == ssh ]]
}

# run-shell performs one tmux format expansion before executing its shell.
tmux_shell() {
  local command
  command="$(shell_join "$@")"
  printf '%s' "${command//#/##}"
}

# display-menu expands command formats once more, before run-shell does.
sidebar_menu_job() {
  local job
  job="run-shell -b $(tmux_quote "$1")"
  printf '%s' "${job//#/##}"
}

# Quoted shell text that runs a sibling script with the sidebar's environment.
canopy_job_command() {
  local script="$1"
  shift
  local -a args=(env "TMUX_CANOPY_STATE=${TMUX_CANOPY_STATE:-}" "TMUX_CANOPY_CLIENT=${TMUX_CANOPY_CLIENT:-}" "TMUX_PANE=${TMUX_PANE:-}")
  local name
  for name in TMUX_CANOPY_WIDTH TMUX_CANOPY_SCOPE TMUX_CANOPY_TRANSITION; do
    [[ -z "${!name+x}" ]] || args+=("$name=${!name}")
  done
  tmux_shell "${args[@]}" "$BASH" "$CANOPY_LIB_DIR/$script" "$@"
}

canopy_refresh_pane() {
  local pane="${1:-}"
  [[ -n "$pane" ]] || return 0
  tmux send-keys -t "$pane" C-r 2>/dev/null || true
}

# A native tmux command prompt for Canopy's own inputs. The response is saved
# to a uniquely named option and read with show-option, so it never becomes tmux
# command syntax. Use %1, not %%: tmux 3.8 made %% escape single quotes for use
# inside '...', so unquoted it left a literal '\'' for every apostrophe typed.
# tmux rewrites every argv string of the block, which is also why no pane id
# (%0) may appear in it: the response would replace that too. Callers double #
# in initial and label text. Returns 0 with CANOPY_REPLY set when accepted, or
# 1 when cancelled. scope is "global" or "window" (with target as window id).
canopy_prompt() {
  local label="$1" initial="${2:-}" scope="${3:-global}" target="${4:-}" client="${5:-}"
  local response_key="@tmux_canopy_prompt_${BASHPID}_${RANDOM}" command response
  local -a cleanup_args=(-gu "$response_key") read_args=(-gv "$response_key")
  local store="set-option -g $response_key %1"
  CANOPY_REPLY=''
  if [[ "$scope" == window ]]; then
    [[ -n "$target" ]] || return 1
    cleanup_args=(-w -u -t "$target" "$response_key")
    read_args=(-w -v -t "$target" "$response_key")
    store="set-option -w -t $(tmux_quote "$target") $response_key %1"
  fi
  # shellcheck disable=SC2064 # Capture the quoted cleanup key before it goes out of scope.
  trap "$(tmux_shell tmux set-option "${cleanup_args[@]}") 2>/dev/null || true" EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP
  command="command-prompt -l"
  [[ -z "$client" ]] || command+=" -t $(tmux_quote "$client")"
  [[ -z "$initial" ]] || command+=" -I $(tmux_quote "$initial")"
  command+=" -p $(tmux_quote "$label") { $store }"
  tmux if-shell -F 1 "$command" || return 1
  if response="$(tmux show-option "${read_args[@]}" 2>/dev/null)"; then
    # shellcheck disable=SC2034 # Callers read CANOPY_REPLY after a 0 return.
    CANOPY_REPLY=$response
    tmux set-option "${cleanup_args[@]}" 2>/dev/null || true
    return 0
  fi
  tmux set-option "${cleanup_args[@]}" 2>/dev/null || true
  return 1
}

# Fixed, bounded operational messages only. Never retain stderr, environment,
# source rows, previews, buffer samples, command output, or terminal contents.
sidebar_display_menu() {
  local owner="$1" pane="$2"
  shift 2
  [[ -n "$owner" ]] || return 0
  tmux display-menu -c "$owner" -t "$pane" "$@"
}

sidebar_failure() {
  local owner="${1:-}" code="$2" message="$3" key='' stamp candidate
  [[ -n "$owner" ]] || { printf 'tmux-canopy: %s\n' "$message" >&2; return 0; }
  message="${message:0:256}"
  canopy_client_key "$owner"
  key=$CANOPY_KEY
  stamp="$(date -u +%FT%TZ 2>/dev/null || printf 'time-unavailable')"
  if [[ "$key" =~ ^[0-9]+$ ]]; then
    tmux set-option -gq "@tmux_canopy_failure_$key" "$stamp [$code] $message" 2>/dev/null || true
  fi
  # Never let an absent/stale owner redirect the message to another client.
  # Avoid awk/grep here so missing dependencies can still be reported.
  while IFS= read -r candidate; do
    if [[ "$candidate" == "$owner" ]]; then
      tmux display-message -c "$owner" -d 7000 "tmux-canopy: $message" 2>/dev/null || true
      break
    fi
  done < <(tmux list-clients -F '#{client_tty}' 2>/dev/null)
}

sidebar_clean_fzf() {
  env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND "$@"
}

sidebar_preflight() {
  local owner="${1:-}" target="${2:-}" dependency helper commands rc scratch
  if ((BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
    sidebar_failure "$owner" bash-version 'Bash 4.4 or newer is required (NUL-delimited record handling).'
    return 1
  fi
  for dependency in tmux bash awk mktemp fzf grep date rm env; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
      sidebar_failure "$owner" dependency "Required executable is missing: $dependency. See scripts/doctor."
      return 1
    fi
  done
  : "${TMUX_CANOPY_FZF_BINARY:=$(command -v fzf)}"
  SIDEBAR_FZF_BINARY="$TMUX_CANOPY_FZF_BINARY"
  for helper in sidebar sidebar-source tree-source sidebar-action tree-action sidebar-preview tree-preview \
    view-header doctor help tree-filter quick-switch preview-popup pane-preview agent-preview codex-preview ssh-preview agent-refresh agent-expiry agent-animate animate-frame preview-mode info process-source buffer-source navigate follow \
    refresh-sidebar cleanup reap-empty resize sync-width responsive-width mouse-resize notify content-layout restore-window-layout balance-window \
    details directory-refresh jump-current jump-agent; do
    if [[ ! -f "$SCRIPT_DIR/$helper" || ! -r "$SCRIPT_DIR/$helper" || ! -x "$SCRIPT_DIR/$helper" ]]; then
      sidebar_failure "$owner" install "Required helper is missing or not executable: $helper. Restore the plugin installation."
      return 1
    fi
  done
  for helper in buffer-lib.sh config-lib.sh directory-prompt.sh git-lib.sh lib.sh navigation.sh notification-lib.sh path-lib.sh ssh-lib.sh state-lib.sh theme-lib.sh launch-lib.sh ui-options.sh ../lib/apps.tsv ../lib/apps-lib.sh ../lib/tree-render.awk ../lib/animate.py ../lib/agent-process.sh ../lib/agent-process.py ../lib/content-layout.awk ../lib/scale-layout.awk; do
    if [[ ! -f "$SCRIPT_DIR/$helper" || ! -r "$SCRIPT_DIR/$helper" ]]; then
      sidebar_failure "$owner" install "Required library is missing or unreadable: $helper. Restore the plugin installation."
      return 1
    fi
  done
  commands="$(tmux list-commands 2>/dev/null)" || {
    sidebar_failure "$owner" server 'Cannot query the tmux server. See scripts/doctor.'; return 1;
  }
  if [[ ! "$commands" =~ (^|$'\n')run-shell\ .*\[-[^\]]*C ||
        ! "$commands" =~ (^|$'\n')split-window\ .*\[-[^\]]*f ||
        ! "$commands" =~ (^|$'\n')split-window\ .*\[-e\  ||
        ! "$commands" =~ (^|$'\n')display-popup\ .*\[-e\  ||
        ! "$commands" =~ (^|$'\n')display-menu\  ||
        ! "$commands" =~ (^|$'\n')command-prompt\ .*\[-[^\]]*l ||
        "$(tmux display-message -p -t "$target" '#{e|>=:211,65}' 2>/dev/null)" != 1 ]]; then
    sidebar_failure "$owner" tmux-capabilities 'tmux lacks required commands/formats (tested with 3.7c and 3.8). See scripts/doctor.'
    return 1
  fi
  # Parse the actual UI options/bindings with a fixed, non-sensitive input.
  # Filter mode does not start a terminal UI, preview, or key-bound command.
  sidebar_ui_options "$target"
  printf 'H:\theader\theader\0V:probe\tprobe\tprobe\0' | sidebar_clean_fzf "$SIDEBAR_FZF_BINARY" "${SIDEBAR_FZF_ARGS[@]}" --filter=probe >/dev/null 2>&1
  rc=$?
  if ((rc != 0)); then
    sidebar_failure "$owner" fzf-capabilities "fzf rejected the required UI options or configuration (exit $rc; tested with 0.74.4). See scripts/doctor."
    return 1
  fi
  scratch="$(mktemp "${TMPDIR:-/tmp}/tmux-canopy-preflight.XXXXXX" 2>/dev/null)" || {
    sidebar_failure "$owner" temporary-state 'Cannot create private temporary state. Check TMPDIR permissions.'; return 1;
  }
  rm -f -- "$scratch"
}

# An opening focus hook can send Ctrl-O before this pane starts. On macOS
# that toggles FLUSHO, so disabling discard alone leaves fzf output muted.
canopy_sidebar_terminal() {
  stty -echo -icanon -ixon min 1 time 0 status undef discard undef -flusho 2>/dev/null || stty -echo -icanon -ixon min 1 time 0 2>/dev/null || true
}
