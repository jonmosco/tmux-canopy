#!/usr/bin/env bash
# Read and write the sidebar's private TAB-separated state file. Writes replace
# the file atomically so a failed action never truncates it. Reads leave their
# result in CANOPY_STATE_REPLY instead of forking a subshell.

canopy_state_write() {
  local file="$1"
  shift
  local tmp
  tmp="$(mktemp "${file}.XXXXXX")" || return 1
  if (($#)); then
    if ! printf '%s\n' "$@" > "$tmp"; then
      rm -f -- "$tmp"
      return 1
    fi
  elif ! : > "$tmp"; then
    rm -f -- "$tmp"
    return 1
  fi
  mv -- "$tmp" "$file" || { rm -f -- "$tmp"; return 1; }
}

# Value of the first record with this key (everything after its tab).
canopy_state_get() {
  local file="$1" key="$2" line
  CANOPY_STATE_REPLY=''
  [[ -r "$file" ]] || return 1
  while IFS= read -r line; do
    if [[ "$line" == "$key"$'\t'* ]]; then
      # shellcheck disable=SC2034 # Callers read CANOPY_STATE_REPLY after a 0 return.
      CANOPY_STATE_REPLY=${line#*$'\t'}
      return 0
    fi
  done < "$file"
  return 1
}

# Replace every record with this key by key<TAB>value, or append it.
canopy_state_replace() {
  local file="$1" key="$2" value="$3" line
  local -a lines=()
  if [[ -e "$file" ]]; then
    [[ -r "$file" ]] || return 1
    while IFS= read -r line; do
      [[ "$line" == "$key"$'\t'* ]] || lines+=("$line")
    done < "$file"
  fi
  lines+=("$key"$'\t'"$value")
  canopy_state_write "$file" "${lines[@]}"
}

canopy_state_unset() {
  local file="$1" key="$2" line
  local -a lines=()
  local found=0
  [[ -e "$file" ]] || return 0
  [[ -r "$file" ]] || return 1
  while IFS= read -r line; do
    if [[ "$line" == "$key"$'\t'* ]]; then
      found=1
    else
      lines+=("$line")
    fi
  done < "$file"
  ((found)) || return 0
  canopy_state_write "$file" "${lines[@]}"
}

canopy_state_add_line() {
  local file="$1" value="$2" line
  if [[ -r "$file" ]]; then
    while IFS= read -r line; do
      [[ "$line" == "$value" ]] && return 0
    done < "$file"
  fi
  printf '%s\n' "$value" >> "$file"
}

canopy_state_remove_line() {
  local file="$1" value="$2" line
  local -a lines=()
  local found=0
  [[ -e "$file" ]] || return 0
  [[ -r "$file" ]] || return 1
  while IFS= read -r line; do
    if [[ "$line" == "$value" ]]; then
      found=1
    else
      lines+=("$line")
    fi
  done < "$file"
  ((found)) || return 0
  canopy_state_write "$file" "${lines[@]}"
}
