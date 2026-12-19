#!/usr/bin/env bash
# Load the shared app/agent registry (lib/apps.tsv) once per shell.
# shellcheck disable=SC2034 # Arrays are read by agent-process.sh, alert and tree-source.
if [[ -n "${CANOPY_APPS_LIB_LOADED:-}" ]]; then return 0; fi
CANOPY_APPS_LIB_LOADED=1
CANOPY_APPS_FILE="${CANOPY_APPS_FILE:-${BASH_SOURCE[0]%/*}/apps.tsv}"

# Only the fields shell consumers need are kept in memory. Awk consumers read
# the full table directly (glyphs and colors are renderer-only).
declare -gA CANOPY_APP_KIND=() CANOPY_APP_LABEL=() CANOPY_APP_HOSTED=()
declare -ga CANOPY_APP_KEYS=() CANOPY_APP_PACKAGES=() CANOPY_APP_PACKAGE_KINDS=()

canopy_load_apps() {
  local name key label kind hosted packages pkg seen=' ' unused
  while IFS=$'\t' read -r name key label kind unused unused unused hosted packages; do
    [[ -n "$name" && "$name" != \#* ]] || continue
    [[ "$kind" == - ]] && kind=''
    [[ "$packages" == - ]] && packages=''
    CANOPY_APP_KIND[$name]=$kind
    CANOPY_APP_HOSTED[$name]=$hosted
    if [[ "$seen" != *" $key "* ]]; then
      seen+="$key "
      CANOPY_APP_KEYS+=("$key")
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
