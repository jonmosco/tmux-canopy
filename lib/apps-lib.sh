#!/usr/bin/env bash
# Load the shared app/agent registry (lib/apps.tsv) once per shell.
# shellcheck disable=SC2034 # Arrays are read by agent-process.sh, alert and tree-source.
if [[ -n "${CANOPY_APPS_LIB_LOADED:-}" ]]; then return 0; fi
CANOPY_APPS_LIB_LOADED=1
CANOPY_APPS_FILE="${CANOPY_APPS_FILE:-${BASH_SOURCE[0]%/*}/apps.tsv}"

declare -gA CANOPY_APP_KEY=() CANOPY_APP_KIND=() CANOPY_APP_LABEL=()
declare -gA CANOPY_APP_COLOR=() CANOPY_APP_HOSTED=() CANOPY_APP_UNICODE=() CANOPY_APP_NERD=()
declare -ga CANOPY_APP_KEYS=() CANOPY_APP_PACKAGES=() CANOPY_APP_PACKAGE_KINDS=()

canopy_load_apps() {
  local name key label kind unicode nerd color hosted packages
  local pkg
  local -A seen_keys=()
  while IFS=$'\t' read -r name key label kind unicode nerd color hosted packages; do
    [[ -n "$name" && "$name" != \#* ]] || continue
    [[ "$kind" == - ]] && kind=''
    [[ "$packages" == - ]] && packages=''
    CANOPY_APP_KEY[$name]=$key
    CANOPY_APP_KIND[$name]=$kind
    CANOPY_APP_COLOR[$name]=$color
    CANOPY_APP_HOSTED[$name]=$hosted
    if [[ -n "$key" && -z "${seen_keys[$key]:-}" ]]; then
      seen_keys[$key]=1
      CANOPY_APP_KEYS+=("$key")
      CANOPY_APP_UNICODE[$key]=$unicode
      CANOPY_APP_NERD[$key]=$nerd
    fi
    if [[ -n "$kind" && -n "$label" ]]; then
      CANOPY_APP_LABEL[$kind]=$label
    fi
    for pkg in $packages; do
      CANOPY_APP_PACKAGES+=("$pkg")
      CANOPY_APP_PACKAGE_KINDS+=("$kind")
    done
  done < "$CANOPY_APPS_FILE"
}

canopy_load_apps
