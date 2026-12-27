#!/usr/bin/env bash
# Read-only SSH destination and remote title-path helpers.
# Linux walks /proc/<pid> with shell builtins (zero forks); macOS/BSD loads one
# ps table on a cache miss and reuses cached live SSH PIDs via builtin kill -0.
# shellcheck disable=SC2034 # CANOPY_SSH_* are output variables read by callers.

CANOPY_SSH_TARGET=''
CANOPY_SSH_PID=''
CANOPY_SSH_PATH=''

canopy_ssh_ps_loaded=0
declare -gA _CANOPY_SSH_CHILDREN=() _CANOPY_SSH_COMM=() _CANOPY_SSH_ARGS=()
declare -ga _CANOPY_SSH_ARGV=()

canopy_is_ssh_command() {
  local base=${1##*/}
  base=${base%.exe}
  case "$base" in
    ssh|slogin|autossh|mosh-client) return 0 ;;
    *) return 1 ;;
  esac
}

canopy_ssh_carrier() {
  local name=${1#-}
  name=${name##*/}
  name=${name%.exe}
  case "$name" in
    sh|bash|zsh|fish|dash|ksh|mksh|tcsh|csh|nu|xonsh|elvish|pwsh|login|su|sudo|doas|env|nice|nohup|time|timeout|script|stdbuf|caffeinate|direnv|mise|asdf|nix|nix-shell|devbox|sshpass|expect|mosh|autossh) return 0 ;;
    *) return 1 ;;
  esac
}

# Parse an ssh/slogin/autossh/mosh-client argv into CANOPY_SSH_TARGET.
# Ignores ProxyJump/ProxyCommand stdio helpers (-W) and query-only flags (-G/-Q/-V).
canopy_parse_ssh_args() {
  local prog=${1:-} user='' dest='' skip_next='' end_opts=0 token chars idx ch
  CANOPY_SSH_TARGET=''
  shift || return 1
  prog=${prog##*/}
  prog=${prog%.exe}

  if [[ $prog == mosh-client ]]; then
    if [[ ${1:-} == '-#' && -n ${2:-} && ${2:-} != '|' ]]; then
      dest=$2
    else
      for token in "$@"; do
        [[ $token == '|' ]] && break
        [[ $token == -* || -z $token ]] && continue
        dest=$token
        break
      done
    fi
  else
    while (($#)); do
      token=$1
      shift
      if [[ -n $skip_next ]]; then
        if [[ $skip_next == l ]]; then
          user=$token
        elif [[ $skip_next == o ]]; then
          if [[ ${token,,} == user=* ]]; then
            user=${token#*=}
          elif [[ ${token,,} == user[[:space:]]* ]]; then
            user=${token#*[[:space:]]}
            user=${user#"${user%%[![:space:]]*}"}
          elif [[ $token != *=* && $token != *[[:space:]]* ]] && (($# >= 2)); then
            if [[ ${token,,} == user && $1 != -* ]]; then
              user=$1
              shift
            elif [[ $1 != -* ]]; then
              shift
            fi
          fi
        fi
        skip_next=''
        continue
      fi
      if ((!end_opts)) && [[ $token == -- ]]; then
        end_opts=1
        continue
      fi
      if ((!end_opts)) && [[ $token == -?* ]]; then
        chars=${token#-}
        for ((idx = 0; idx < ${#chars}; idx++)); do
          ch=${chars:idx:1}
          case "$ch" in
            W|G|Q|V)
              return 1
              ;;
            B|b|c|D|E|e|F|I|i|J|L|l|m|O|o|p|R|S|w)
              if ((idx + 1 < ${#chars})); then
                if [[ $ch == l ]]; then
                  user=${chars:idx+1}
                elif [[ $ch == o ]]; then
                  token=${chars:idx+1}
                  if [[ ${token,,} == user=* ]]; then
                    user=${token#*=}
                  elif [[ ${token,,} == user[[:space:]]* ]]; then
                    user=${token#*[[:space:]]}
                    user=${user#"${user%%[![:space:]]*}"}
                  fi
                fi
              else
                skip_next=$ch
              fi
              break
              ;;
            M)
              if [[ $prog == autossh ]]; then
                ((idx + 1 < ${#chars})) || skip_next=M
                break
              fi
              ;;
          esac
        done
        continue
      fi
      if [[ -n $token && $token != - ]]; then
        dest=$token
        break
      fi
    done
  fi

  [[ -n $dest ]] || return 1
  if [[ $dest == ssh://* ]]; then
    dest=${dest#ssh://}
    dest=${dest%%/*}
    if [[ $dest == *']:'* ]]; then
      dest="${dest%]:*}]"
    elif [[ $dest == *:* && ${dest#*:} != *:* ]]; then
      dest=${dest%:*}
    fi
  fi
  if [[ -n $user && $dest != *@* ]]; then
    dest="${user}@${dest}"
  fi
  dest=${dest//[[:cntrl:]]/}
  dest=${dest//[[:space:]]/}
  [[ -n $dest && $dest != -* ]] || return 1
  CANOPY_SSH_TARGET=$dest
  return 0
}

_canopy_ssh_proc_argv() {
  local pid=$1 proc_root=${CANOPY_PROC_ROOT:-/proc} arg
  _CANOPY_SSH_ARGV=()
  [[ -r "$proc_root/$pid/cmdline" ]] || return 1
  while IFS= read -r -d '' arg || [[ -n $arg ]]; do
    _CANOPY_SSH_ARGV+=("$arg")
  done < "$proc_root/$pid/cmdline" 2>/dev/null
  ((${#_CANOPY_SSH_ARGV[@]} > 0))
}

_canopy_proc_find_pane_ssh() {
  local root=$1 proc_root=${CANOPY_PROC_ROOT:-/proc} cur tid_file children child depth=0 prog
  local -a queue=() next_queue=()
  local -A seen=()
  [[ -d "$proc_root/$root" ]] || return 1
  _canopy_ssh_proc_argv "$root" || return 1
  prog=${_CANOPY_SSH_ARGV[0]}
  if canopy_is_ssh_command "$prog" && canopy_parse_ssh_args "${_CANOPY_SSH_ARGV[@]}"; then
    CANOPY_SSH_PID=$root
    return 0
  fi
  [[ -r "$proc_root/$root/task/$root/children" ]] || return 2
  canopy_ssh_carrier "$prog" || return 1
  queue=("$root")
  seen[$root]=1
  while ((${#queue[@]} && ++depth < 16)); do
    next_queue=()
    for cur in "${queue[@]}"; do
      for tid_file in "$proc_root/$cur/task/"*/children; do
        [[ -r "$tid_file" ]] || continue
        children=''
        IFS= read -r children < "$tid_file" 2>/dev/null || [[ -n $children ]] || continue
        for child in $children; do
          [[ $child =~ ^[1-9][0-9]*$ && -z "${seen[$child]:-}" ]] || continue
          seen[$child]=1
          _canopy_ssh_proc_argv "$child" || continue
          prog=${_CANOPY_SSH_ARGV[0]}
          if canopy_is_ssh_command "$prog" && canopy_parse_ssh_args "${_CANOPY_SSH_ARGV[@]}"; then
            CANOPY_SSH_PID=$child
            return 0
          fi
          canopy_ssh_carrier "$prog" && next_queue+=("$child")
        done
      done
    done
    queue=("${next_queue[@]}")
  done
  return 1
}

canopy_load_ssh_ps() {
  ((canopy_ssh_ps_loaded)) && return 0
  canopy_ssh_ps_loaded=1
  local raw pid ppid argv0 rest comm
  raw="$(ps -eo pid=,ppid=,args= 2>/dev/null)" || return 1
  while IFS=' ' read -r pid ppid argv0 rest; do
    [[ $pid =~ ^[1-9][0-9]*$ && $ppid =~ ^[0-9]+$ && -n $argv0 ]] || continue
    comm=${argv0#-}
    comm=${comm##*/}
    comm=${comm%.exe}
    _CANOPY_SSH_COMM[$pid]=$comm
    _CANOPY_SSH_ARGS[$pid]="$argv0${rest:+ $rest}"
    _CANOPY_SSH_CHILDREN[$ppid]+="${_CANOPY_SSH_CHILDREN[$ppid]:+ }$pid"
  done <<< "$raw"
  return 0
}

# Resolve the shallowest active SSH connection under pane_pid (CANOPY_SSH_TARGET,
# CANOPY_SSH_PID). Breadth-first order picks the user's ssh command ahead of any
# child ProxyJump/ProxyCommand tunnel process.
canopy_find_pane_ssh() {
  local root=${1:-} cur child comm depth=0
  local -a queue=() next_queue=() args=()
  local -A seen=()
  CANOPY_SSH_TARGET=''
  CANOPY_SSH_PID=''
  [[ $root =~ ^[1-9][0-9]*$ ]] || return 1

  if [[ -n "${CANOPY_PROC_ROOT:-}" || -d /proc/self ]] && ! declare -F ps >/dev/null; then
    _canopy_proc_find_pane_ssh "$root"
    case $? in
      0) return 0 ;;
      1) return 1 ;;
    esac
  fi

  canopy_load_ssh_ps || return 1
  comm=${_CANOPY_SSH_COMM[$root]:-}
  [[ -n $comm ]] || return 1
  if canopy_is_ssh_command "$comm"; then
    read -ra args <<< "${_CANOPY_SSH_ARGS[$root]}"
    if canopy_parse_ssh_args "${args[@]}"; then
      CANOPY_SSH_PID=$root
      return 0
    fi
  fi
  canopy_ssh_carrier "$comm" || return 1
  queue=("$root")
  seen[$root]=1
  while ((${#queue[@]} && ++depth < 16)); do
    next_queue=()
    for cur in "${queue[@]}"; do
      for child in ${_CANOPY_SSH_CHILDREN[$cur]:-}; do
        [[ -z "${seen[$child]:-}" ]] || continue
        seen[$child]=1
        comm=${_CANOPY_SSH_COMM[$child]:-}
        if canopy_is_ssh_command "$comm"; then
          read -ra args <<< "${_CANOPY_SSH_ARGS[$child]}"
          if canopy_parse_ssh_args "${args[@]}"; then
            CANOPY_SSH_PID=$child
            return 0
          fi
        fi
        canopy_ssh_carrier "$comm" && next_queue+=("$child")
      done
    done
    queue=("${next_queue[@]}")
  done
  return 1
}

# Extract a remote working directory reported in pane_title ("[user@]host:path")
# while ignoring stale pre-SSH titles from the local host.
canopy_ssh_remote_path() {
  local title=${1:-} local_host=${2:-} target=${3:-}
  local title_host title_path local_short title_short target_host
  CANOPY_SSH_PATH=''
  [[ -n $title ]] || return 1
  if [[ $title =~ ^([A-Za-z0-9._-]+@)?(\[[0-9A-Fa-f:]+\]|[A-Za-z0-9._-]+):[[:space:]]*(~(/[^[:cntrl:]]*)?|/[^[:cntrl:]]*)$ ]]; then
    title_host=${BASH_REMATCH[2]}
    title_path=${BASH_REMATCH[3]}
    while [[ $title_path == *[[:space:]] ]]; do
      title_path=${title_path%[[:space:]]}
    done
    local_short=${local_host%%.*}
    title_short=${title_host%%.*}
    target_host=${target#*@}
    target_host=${target_host%%.*}
    if [[ -n $local_short && ${title_short,,} == "${local_short,,}" &&
          ${target_host,,} != "${local_short,,}" && ${target_host,,} != localhost &&
          $target_host != 127.* && $target_host != '[::1]' && $target_host != '::1' ]]; then
      return 1
    fi
    CANOPY_SSH_PATH=$title_path
    return 0
  fi
  return 1
}

# Convenience helper for single-pane callers (previews/inspector).
canopy_pane_ssh() {
  local pane_pid=${1:-} command=${2:-} title=${3:-} local_host=${4:-}
  CANOPY_SSH_TARGET=''
  CANOPY_SSH_PATH=''
  canopy_is_ssh_command "$command" || return 1
  canopy_find_pane_ssh "$pane_pid" || return 1
  canopy_ssh_remote_path "$title" "$local_host" "$CANOPY_SSH_TARGET" || true
  return 0
}
