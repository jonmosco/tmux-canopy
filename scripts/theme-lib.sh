#!/usr/bin/env bash
# Resolve sidebar colors from tmux styles (ansi), built-in named presets, or
# the fixed ANSI palette, plus per-role @tmux-canopy-color-* overrides.
# Results land in CANOPY_THEME, CANOPY_THEME_LIGHT, and CANOPY_COLOR_*
# variables. CANOPY_REPLY is used for single-value helpers. Prefer freezing
# once at sidebar open so Ctrl-r does not re-sample.

# Extract fg= or bg= from a tmux style string. default / empty → CANOPY_REPLY="".
canopy_style_attr() {
  local style="${1:-}" attr="${2:-fg}" rest pair key value
  CANOPY_REPLY=
  [[ -n "$style" && "$style" != default ]] || return 0
  rest=$style
  while [[ -n "$rest" ]]; do
    pair=${rest%%,*}
    if [[ "$rest" == *,* ]]; then rest=${rest#*,}; else rest=; fi
    pair=${pair#"${pair%%[![:space:]]*}"}
    pair=${pair%"${pair##*[![:space:]]}"}
    [[ "$pair" == *=* ]] || continue
    key=${pair%%=*}
    value=${pair#*=}
    [[ "$key" == "$attr" ]] || continue
    [[ -n "$value" && "$value" != default ]] || return 0
    # colourN → N for fzf/ansi converters.
    if [[ "$value" =~ ^[Cc]olou?r([0-9]{1,3})$ ]]; then
      CANOPY_REPLY=${BASH_REMATCH[1]}
    else
      CANOPY_REPLY=$value
    fi
    return 0
  done
}

# Map a color token to an fzf --color value (0-255, #rrggbb), or empty.
canopy_color_to_fzf() {
  local value="${1:-}" lower
  CANOPY_REPLY=
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  [[ -n "$value" ]] || return 0
  if [[ "$value" =~ ^#[[:xdigit:]]{6}$ ]]; then
    CANOPY_REPLY=$value
    return 0
  fi
  lower=${value,,}
  if [[ "$lower" =~ ^colou?r([0-9]{1,3})$ ]]; then
    value=${BASH_REMATCH[1]}
  fi
  if [[ "$value" =~ ^([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])$ ]]; then
    CANOPY_REPLY=$value
    return 0
  fi
  case "$lower" in
    black) CANOPY_REPLY=0 ;;
    red) CANOPY_REPLY=1 ;;
    green) CANOPY_REPLY=2 ;;
    yellow) CANOPY_REPLY=3 ;;
    blue) CANOPY_REPLY=4 ;;
    magenta) CANOPY_REPLY=5 ;;
    cyan) CANOPY_REPLY=6 ;;
    white) CANOPY_REPLY=7 ;;
    brightblack) CANOPY_REPLY=8 ;;
    brightred) CANOPY_REPLY=9 ;;
    brightgreen) CANOPY_REPLY=10 ;;
    brightyellow) CANOPY_REPLY=11 ;;
    brightblue) CANOPY_REPLY=12 ;;
    brightmagenta) CANOPY_REPLY=13 ;;
    brightcyan) CANOPY_REPLY=14 ;;
    brightwhite) CANOPY_REPLY=15 ;;
    *) CANOPY_REPLY= ;;
  esac
}

# Map a color token to an ANSI SGR sequence (bold for the classic 8 named colors).
canopy_color_to_ansi() {
  local value="${1:-}" r g b
  CANOPY_REPLY=
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  [[ -n "$value" ]] || return 0
  if [[ "$value" =~ ^#([[:xdigit:]]{2})([[:xdigit:]]{2})([[:xdigit:]]{2})$ ]]; then
    r=$((16#${BASH_REMATCH[1]}))
    g=$((16#${BASH_REMATCH[2]}))
    b=$((16#${BASH_REMATCH[3]}))
    printf -v CANOPY_REPLY '\033[38;2;%d;%d;%dm' "$r" "$g" "$b"
    return 0
  fi
  if [[ "$value" =~ ^([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])$ ]]; then
    printf -v CANOPY_REPLY '\033[38;5;%sm' "$value"
    return 0
  fi
  if [[ "${value,,}" =~ ^colou?r([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])$ ]]; then
    printf -v CANOPY_REPLY '\033[38;5;%sm' "${BASH_REMATCH[1]}"
    return 0
  fi
  canopy_color_to_fzf "$value"
  [[ -n "$CANOPY_REPLY" ]] || return 0
  case "$CANOPY_REPLY" in
    0) CANOPY_REPLY=$'\033[1;30m' ;;
    1) CANOPY_REPLY=$'\033[1;31m' ;;
    2) CANOPY_REPLY=$'\033[1;32m' ;;
    3) CANOPY_REPLY=$'\033[1;33m' ;;
    4) CANOPY_REPLY=$'\033[1;34m' ;;
    5) CANOPY_REPLY=$'\033[1;35m' ;;
    6) CANOPY_REPLY=$'\033[1;36m' ;;
    7) CANOPY_REPLY=$'\033[1;37m' ;;
    *) printf -v CANOPY_REPLY '\033[38;5;%sm' "$CANOPY_REPLY" ;;
  esac
}

canopy_theme_fixed() {
  CANOPY_THEME=fixed
  CANOPY_THEME_LIGHT=0
  CANOPY_COLOR_FG_FZF='-1'
  CANOPY_COLOR_ACCENT_FZF=6
  CANOPY_COLOR_ACTIVE_FZF=2
  CANOPY_COLOR_ATTENTION_FZF=3
  CANOPY_COLOR_ERROR_FZF=1
  CANOPY_COLOR_MUTED_FZF=245
  CANOPY_COLOR_BORDER_FZF='-1'
  CANOPY_COLOR_SELECTION_BG=236
  CANOPY_COLOR_SELECTION_FG=
  CANOPY_COLOR_ACCENT_ANSI=$'\033[1;36m'
  CANOPY_COLOR_ACTIVE_ANSI=$'\033[1;32m'
  CANOPY_COLOR_ATTENTION_ANSI=$'\033[1;33m'
  CANOPY_COLOR_ERROR_ANSI=$'\033[1;31m'
  CANOPY_COLOR_MUTED_ANSI=$'\033[38;5;245m'
  CANOPY_COLOR_BG_HEX=''
  CANOPY_COLOR_SIDEBAR_BG_FZF='-1'
  CANOPY_COLOR_HEADER_BG_FZF='-1'
  CANOPY_COLOR_FOOTER_BG_FZF='-1'
  CANOPY_COLOR_PREVIEW_BG_FZF='-1'
  CANOPY_COLOR_SIDEBAR_BORDER_FZF='-1'
  CANOPY_COLOR_PATH_ANSI=''
  CANOPY_COLOR_GUIDE_ANSI=''
  CANOPY_COLOR_FOLDER_ANSI=''
  CANOPY_COLOR_SESSION_ANSI=''
  CANOPY_COLOR_ICON_BLUE_ANSI=''
  CANOPY_COLOR_ICON_YELLOW_ANSI=''
  CANOPY_COLOR_ICON_RED_ANSI=''
  CANOPY_COLOR_ICON_CYAN_ANSI=''
  CANOPY_COLOR_ICON_PURPLE_ANSI=''
  CANOPY_COLOR_ICON_NEUTRAL_ANSI=''
  CANOPY_SELECTION_EXPLICIT=0
}

# Convert a color token to #rrggbb in CANOPY_REPLY when representable.
canopy_color_to_hex() {
  local value="${1:-}" token n idx ri gi bi r g b gray
  canopy_color_to_fzf "$value"
  token=$CANOPY_REPLY
  CANOPY_REPLY=
  [[ -n "$token" ]] || return 1
  if [[ "$token" == \#* ]]; then
    CANOPY_REPLY=${token,,}
    return 0
  fi
  [[ "$token" =~ ^[0-9]+$ ]] || return 1
  n=$((10#$token))
  case "$n" in
    0) CANOPY_REPLY='#000000'; return 0 ;;
    1) CANOPY_REPLY='#cd0000'; return 0 ;;
    2) CANOPY_REPLY='#00cd00'; return 0 ;;
    3) CANOPY_REPLY='#cdcd00'; return 0 ;;
    4) CANOPY_REPLY='#0000ee'; return 0 ;;
    5) CANOPY_REPLY='#cd00cd'; return 0 ;;
    6) CANOPY_REPLY='#00cdcd'; return 0 ;;
    7) CANOPY_REPLY='#e5e5e5'; return 0 ;;
    8) CANOPY_REPLY='#7f7f7f'; return 0 ;;
    9) CANOPY_REPLY='#ff0000'; return 0 ;;
    10) CANOPY_REPLY='#00ff00'; return 0 ;;
    11) CANOPY_REPLY='#ffff00'; return 0 ;;
    12) CANOPY_REPLY='#5c5cff'; return 0 ;;
    13) CANOPY_REPLY='#ff00ff'; return 0 ;;
    14) CANOPY_REPLY='#00ffff'; return 0 ;;
    15) CANOPY_REPLY='#ffffff'; return 0 ;;
  esac
  if (( n >= 16 && n <= 231 )); then
    idx=$((n - 16))
    ri=$((idx / 36))
    gi=$(((idx / 6) % 6))
    bi=$((idx % 6))
    r=$((ri == 0 ? 0 : 55 + 40 * ri))
    g=$((gi == 0 ? 0 : 55 + 40 * gi))
    b=$((bi == 0 ? 0 : 55 + 40 * bi))
    printf -v CANOPY_REPLY '#%02x%02x%02x' "$r" "$g" "$b"
    return 0
  fi
  if (( n >= 232 && n <= 255 )); then
    gray=$((8 + 10 * (n - 232)))
    printf -v CANOPY_REPLY '#%02x%02x%02x' "$gray" "$gray" "$gray"
    return 0
  fi
  return 1
}

# Mix a tint into a base hex color. The weight is the tint percentage.
canopy_mix_hex() {
  local base tint weight out='#' i rb gb channel
  base=${1:-}
  tint=${2:-}
  weight=${3:-10}
  canopy_color_to_hex "$base" || return 1
  base=$CANOPY_REPLY
  canopy_color_to_hex "$tint" || return 1
  tint=$CANOPY_REPLY
  [[ "$weight" =~ ^[0-9]+$ ]] || weight=10
  for i in 1 3 5; do
    rb=$((16#${base:i:2}))
    gb=$((16#${tint:i:2}))
    printf -v channel '%02x' "$(((rb * (100 - weight) + gb * weight + 50) / 100))"
    out+=$channel
  done
  CANOPY_REPLY=$out
}

# Derive the tinted dock surface from the resolved theme. The body gets a 6%
# accent wash over the theme background, with stronger header/footer bands and
# a mixed accent border. An explicit sidebar-bg override pins the body and the
# header/footer/preview bands tint from it.
canopy_derive_sidebar_colors() {
  local override="${1:-}" header_override="${2:-}" footer_override="${3:-}"
  local preview_override="${4:-}" border_override="${5:-}"
  local base accent border
  CANOPY_COLOR_SIDEBAR_BG_FZF='-1'
  CANOPY_COLOR_HEADER_BG_FZF='-1'
  CANOPY_COLOR_FOOTER_BG_FZF='-1'
  CANOPY_COLOR_PREVIEW_BG_FZF='-1'
  CANOPY_COLOR_SIDEBAR_BORDER_FZF=${CANOPY_COLOR_BORDER_FZF:--1}
  case "${CANOPY_THEME:-}" in
    fixed|mono) return 0 ;;
    # ansi inherits styles, not the terminal's background color; an opaque
    # tint derived from tmux status colors would not match the terminal.
    ansi)
      [[ -n "$override$header_override$footer_override$preview_override$border_override" ]] || return 0
      ;;
  esac
  base=${CANOPY_COLOR_BG_HEX:-}
  if [[ -z "$base" ]]; then
    if (( ${CANOPY_THEME_LIGHT:-0} == 1 )); then base='#f5f5f7'; else base='#1e1e2e'; fi
  fi
  accent=''
  canopy_color_to_hex "${CANOPY_COLOR_ACCENT_FZF:-}" && accent=$CANOPY_REPLY
  if [[ -n "$override" ]] && canopy_color_to_hex "$override"; then
    base=$CANOPY_REPLY
    CANOPY_COLOR_SIDEBAR_BG_FZF=$base
    if [[ -n "$accent" ]]; then
      canopy_mix_hex "$base" "$accent" 12 && CANOPY_COLOR_HEADER_BG_FZF=$CANOPY_REPLY
      canopy_mix_hex "$base" "$accent" 5 && CANOPY_COLOR_FOOTER_BG_FZF=$CANOPY_REPLY
      canopy_mix_hex "$base" "$accent" 4 && CANOPY_COLOR_PREVIEW_BG_FZF=$CANOPY_REPLY
    fi
  elif [[ "${CANOPY_THEME:-}" != ansi && -n "$accent" ]]; then
    canopy_mix_hex "$base" "$accent" 6 || return 0
    CANOPY_COLOR_SIDEBAR_BG_FZF=$CANOPY_REPLY
    canopy_mix_hex "$base" "$accent" 12 && CANOPY_COLOR_HEADER_BG_FZF=$CANOPY_REPLY
    canopy_mix_hex "$base" "$accent" 5 && CANOPY_COLOR_FOOTER_BG_FZF=$CANOPY_REPLY
    canopy_mix_hex "$base" "$accent" 4 && CANOPY_COLOR_PREVIEW_BG_FZF=$CANOPY_REPLY
  fi
  if [[ -n "$accent" ]] && { [[ "${CANOPY_THEME:-}" != ansi ]] || [[ -n "$override" ]]; } && \
     canopy_color_to_hex "${CANOPY_COLOR_BORDER_FZF:-}"; then
    border=$CANOPY_REPLY
    canopy_mix_hex "$border" "$accent" 50 && CANOPY_COLOR_SIDEBAR_BORDER_FZF=$CANOPY_REPLY
  fi
  if [[ -n "$header_override" ]] && canopy_color_to_fzf "$header_override"; then
    CANOPY_COLOR_HEADER_BG_FZF=$CANOPY_REPLY
  fi
  if [[ -n "$footer_override" ]] && canopy_color_to_fzf "$footer_override"; then
    CANOPY_COLOR_FOOTER_BG_FZF=$CANOPY_REPLY
  fi
  if [[ -n "$preview_override" ]] && canopy_color_to_fzf "$preview_override"; then
    CANOPY_COLOR_PREVIEW_BG_FZF=$CANOPY_REPLY
  fi
  if [[ -n "$border_override" ]] && canopy_color_to_fzf "$border_override"; then
    CANOPY_COLOR_SIDEBAR_BORDER_FZF=$CANOPY_REPLY
  fi
}

# Lift a component color away from its background until secondary text and
# icons have enough luma separation to read. Defaults use this; explicit
# @tmux-canopy-color-* overrides are kept verbatim.
canopy_readable_hex() {
  local tint="${1:-}" bg="${2:-}" target='#ffffff' weight tl bl fl gap
  canopy_color_to_hex "$tint" || return 1
  tint=$CANOPY_REPLY
  if [[ -z "$bg" ]] || ! canopy_color_to_hex "$bg"; then
    CANOPY_REPLY=$tint
    return 0
  fi
  bg=$CANOPY_REPLY
  canopy_color_luma "$tint"; tl=$CANOPY_REPLY
  canopy_color_luma "$bg"; bl=$CANOPY_REPLY
  if (( bl < 500 )); then
    target='#ffffff'
    if [[ "${CANOPY_COLOR_FG_FZF:-}" == \#* ]]; then
      canopy_color_luma "$CANOPY_COLOR_FG_FZF"; fl=$CANOPY_REPLY
      (( fl > bl + 150 )) && target=$CANOPY_COLOR_FG_FZF
    fi
  else
    target='#000000'
    if [[ "${CANOPY_COLOR_FG_FZF:-}" == \#* ]]; then
      canopy_color_luma "$CANOPY_COLOR_FG_FZF"; fl=$CANOPY_REPLY
      (( fl + 150 < bl )) && target=$CANOPY_COLOR_FG_FZF
    fi
  fi
  gap=$((tl > bl ? tl - bl : bl - tl))
  if (( gap < 300 )); then
    for weight in 20 40 60 80; do
      canopy_mix_hex "$tint" "$target" "$weight"
      tint=$CANOPY_REPLY
      canopy_color_luma "$tint"; tl=$CANOPY_REPLY
      gap=$((tl > bl ? tl - bl : bl - tl))
      (( gap >= 300 )) && break
    done
  fi
  CANOPY_REPLY=$tint
}

# Fill in the component defaults after the dock surface and semantic overrides
# are known. Every component can also be pinned with @tmux-canopy-color-<role>.
canopy_finalize_component_colors() {
  local path_override="${1:-}" guide_override="${2:-}" folder_override="${3:-}"
  local session_override="${4:-}" blue_override="${5:-}" yellow_override="${6:-}"
  local red_override="${7:-}" cyan_override="${8:-}" purple_override="${9:-}"
  local neutral_override="${10:-}" muted_override="${11:-}" bg token role

  bg=${CANOPY_COLOR_SIDEBAR_BG_FZF:--1}
  if [[ -z "$muted_override" && "$bg" == \#* ]] && \
     canopy_readable_hex "${CANOPY_COLOR_MUTED_FZF:-}" "$bg"; then
    CANOPY_COLOR_MUTED_FZF=$CANOPY_REPLY
    canopy_color_to_ansi "$CANOPY_REPLY"
    CANOPY_COLOR_MUTED_ANSI=$CANOPY_REPLY
  fi

  if [[ -n "$path_override" ]] && canopy_color_to_ansi "$path_override"; then
    CANOPY_COLOR_PATH_ANSI=$CANOPY_REPLY
  else
    CANOPY_COLOR_PATH_ANSI=$CANOPY_COLOR_MUTED_ANSI
  fi
  if [[ -n "$guide_override" ]] && canopy_color_to_ansi "$guide_override"; then
    CANOPY_COLOR_GUIDE_ANSI=$CANOPY_REPLY
  else
    CANOPY_COLOR_GUIDE_ANSI=$CANOPY_COLOR_MUTED_ANSI
  fi

  if [[ -n "$folder_override" ]] && canopy_color_to_ansi "$folder_override"; then
    CANOPY_COLOR_FOLDER_ANSI=$CANOPY_REPLY
  else
    token=${CANOPY_COLOR_ACCENT_FZF:-6}
    if [[ "$bg" == \#* ]] && canopy_readable_hex "$token" "$bg"; then
      token=$CANOPY_REPLY
    fi
    canopy_color_to_ansi "$token"
    CANOPY_COLOR_FOLDER_ANSI=$CANOPY_REPLY
  fi
  if [[ -n "$session_override" ]] && canopy_color_to_ansi "$session_override"; then
    CANOPY_COLOR_SESSION_ANSI=$CANOPY_REPLY
  else
    token=${CANOPY_COLOR_ACTIVE_FZF:-2}
    if [[ "$bg" == \#* ]] && canopy_readable_hex "$token" "$bg"; then
      token=$CANOPY_REPLY
    fi
    canopy_color_to_ansi "$token"
    CANOPY_COLOR_SESSION_ANSI=$CANOPY_REPLY
  fi

  # Named presets derive app icon colors from the theme roles so every icon
  # follows the palette and stays readable on the dock. ansi keeps its classic
  # terminal palette unless the user pins an icon role.
  if [[ "${CANOPY_THEME:-}" != ansi || "$bg" == \#* ]]; then
    _canopy_set_component_icon() {
      local override="$1" role="$2" value="$3"
      if [[ -n "$override" ]] && canopy_color_to_ansi "$override"; then
        printf -v "$role" '%s' "$CANOPY_REPLY"
        return 0
      fi
      token=$value
      if [[ "$bg" == \#* ]] && canopy_readable_hex "$token" "$bg"; then
        token=$CANOPY_REPLY
      fi
      canopy_color_to_ansi "$token"
      printf -v "$role" '%s' "$CANOPY_REPLY"
    }
    _canopy_set_component_icon "$blue_override" CANOPY_COLOR_ICON_BLUE_ANSI "${CANOPY_COLOR_ACCENT_FZF:-6}"
    _canopy_set_component_icon "$yellow_override" CANOPY_COLOR_ICON_YELLOW_ANSI "${CANOPY_COLOR_ATTENTION_FZF:-3}"
    _canopy_set_component_icon "$red_override" CANOPY_COLOR_ICON_RED_ANSI "${CANOPY_COLOR_ERROR_FZF:-1}"
    _canopy_set_component_icon "$cyan_override" CANOPY_COLOR_ICON_CYAN_ANSI "${CANOPY_COLOR_ACTIVE_FZF:-2}"
    _canopy_set_component_icon "$purple_override" CANOPY_COLOR_ICON_PURPLE_ANSI "${CANOPY_COLOR_ACCENT_FZF:-6}"
    _canopy_set_component_icon "$neutral_override" CANOPY_COLOR_ICON_NEUTRAL_ANSI "${CANOPY_COLOR_MUTED_FZF:-245}"
    unset -f _canopy_set_component_icon
  else
    [[ -z "$blue_override" ]] || canopy_set_role_color icon-blue "$blue_override" || true
    [[ -z "$yellow_override" ]] || canopy_set_role_color icon-yellow "$yellow_override" || true
    [[ -z "$red_override" ]] || canopy_set_role_color icon-red "$red_override" || true
    [[ -z "$cyan_override" ]] || canopy_set_role_color icon-cyan "$cyan_override" || true
    [[ -z "$purple_override" ]] || canopy_set_role_color icon-purple "$purple_override" || true
    [[ -z "$neutral_override" ]] || canopy_set_role_color icon-neutral "$neutral_override" || true
  fi
}

# Perceived brightness, 0–1000. Empty when the token is not hex.
canopy_hex_luma() {
  local hex="${1#\#}" r g b
  CANOPY_REPLY=
  [[ "$hex" =~ ^[[:xdigit:]]{6}$ ]] || return 0
  r=$((16#${hex:0:2})) g=$((16#${hex:2:2})) b=$((16#${hex:4:2}))
  CANOPY_REPLY=$(( (299 * r + 587 * g + 114 * b) / 255 ))
}

# Perceived brightness, 0–1000, for #rrggbb, 0–255, or named ANSI colors.
canopy_color_luma() {
  local token="${1:-}" n idx ri gi bi r g b gray
  CANOPY_REPLY=
  [[ -n "$token" && "$token" != -1 ]] || return 0
  canopy_color_to_fzf "$token"
  token=$CANOPY_REPLY
  [[ -n "$token" ]] || return 0
  if [[ "$token" == \#* ]]; then
    canopy_hex_luma "$token"
    return 0
  fi
  n=$((10#$token))
  if (( n >= 232 )); then
    gray=$(( 8 + 10 * (n - 232) ))
    CANOPY_REPLY=$(( gray * 1000 / 255 ))
  elif (( n >= 16 )); then
    idx=$(( n - 16 ))
    ri=$(( idx / 36 ))
    gi=$(( (idx / 6) % 6 ))
    bi=$(( idx % 6 ))
    r=$(( ri ? 55 + 40 * ri : 0 ))
    g=$(( gi ? 55 + 40 * gi : 0 ))
    b=$(( bi ? 55 + 40 * bi : 0 ))
    CANOPY_REPLY=$(( (299 * r + 587 * g + 114 * b) / 255 ))
  else
    case "$n" in
      0)  CANOPY_REPLY=0 ;;
      1)  CANOPY_REPLY=240 ;;
      2)  CANOPY_REPLY=470 ;;
      3)  CANOPY_REPLY=710 ;;
      4)  CANOPY_REPLY=180 ;;
      5)  CANOPY_REPLY=330 ;;
      6)  CANOPY_REPLY=560 ;;
      7)  CANOPY_REPLY=750 ;;
      8)  CANOPY_REPLY=330 ;;
      9)  CANOPY_REPLY=410 ;;
      10) CANOPY_REPLY=710 ;;
      11) CANOPY_REPLY=890 ;;
      12) CANOPY_REPLY=390 ;;
      13) CANOPY_REPLY=520 ;;
      14) CANOPY_REPLY=780 ;;
      15) CANOPY_REPLY=1000 ;;
    esac
  fi
}

# Pick a contrasting foreground token for solid accent selection bars.
canopy_solid_fg() {
  local accent="${1:-6}" luma=560
  canopy_color_luma "$accent"
  [[ -z "$CANOPY_REPLY" ]] || luma=$CANOPY_REPLY
  if [[ "$accent" == \#* ]]; then
    if (( luma < 450 )); then CANOPY_REPLY='#ffffff'; else CANOPY_REPLY='#000000'; fi
  elif [[ "$accent" =~ ^[0-9]+$ ]] && (( 10#$accent >= 16 || ${CANOPY_THEME_LIGHT:-0} == 1 )); then
    if (( luma < 450 )); then CANOPY_REPLY=231; else CANOPY_REPLY=16; fi
  else
    if (( luma < 450 )); then CANOPY_REPLY=15; else CANOPY_REPLY=0; fi
  fi
}

# True when two 0–1000 luma values can be told apart as foreground and background.
canopy_luma_contrast_ok() {
  local hi=$1 lo=$2
  (( hi < lo )) && { hi=$2; lo=$1; }
  # 1.8 rejects a foreground that is the background (Dracula mode fg #282a36
  # on status bg #282a36) and keeps pastel accents such as Nord green; a 280
  # luma gap keeps warm amber/ochre accents on high-luma light backgrounds.
  (( (hi + 50) * 10 / (lo + 50) >= 18 || hi - lo >= 280 ))
}

# mode-style fg is the color of text on the mode highlight (often the theme's
# dark background). Drawn on the terminal itself it vanishes. Skip any
# foreground that does not contrast with the status background when we know it.
canopy_first_style_color() {
  local attr="$1" style token luma
  shift
  CANOPY_REPLY=
  for style in "$@"; do
    canopy_style_attr "$style" "$attr"
    token=$CANOPY_REPLY
    [[ -n "$token" ]] || continue
    canopy_color_to_fzf "$token"
    token=$CANOPY_REPLY
    [[ -n "$token" ]] || continue
    if [[ "$attr" == fg && "${CANOPY_FG_CONTRAST:-1}" == 1 && -n "${CANOPY_BG_LUMA:-}" ]] && \
       { [[ "$token" == \#* ]] || (( 10#$token >= 16 )); }; then
      canopy_color_luma "$token"
      luma=$CANOPY_REPLY
      [[ -n "$luma" ]] || continue
      canopy_luma_contrast_ok "$luma" "$CANOPY_BG_LUMA" || continue
    fi
    CANOPY_REPLY=$token
    return 0
  done
  CANOPY_REPLY=
}

# A dark status background used as the selection bar matches the terminal and
# hides the row. Lift it enough to see.
canopy_lift_dark_hex() {
  local hex="${1#\#}" channel out i
  CANOPY_REPLY=$1
  [[ "$hex" =~ ^[[:xdigit:]]{6}$ ]] || return 0
  out='#'
  for ((i = 0; i < 6; i += 2)); do
    channel=$((16#${hex:i:2} + 48))
    (( channel > 255 )) && channel=255
    printf -v channel '%02x' "$channel"
    out+=$channel
  done
  CANOPY_REPLY=$out
}

# Symmetric adjustment for light themes: an inherited near-white status
# background disappears on a matching light terminal unless shaded slightly.
canopy_darken_light_hex() {
  local hex="${1#\#}" channel out i
  CANOPY_REPLY=$1
  [[ "$hex" =~ ^[[:xdigit:]]{6}$ ]] || return 0
  out='#'
  for ((i = 0; i < 6; i += 2)); do
    channel=$((16#${hex:i:2} - 32))
    (( channel < 0 )) && channel=0
    printf -v channel '%02x' "$channel"
    out+=$channel
  done
  CANOPY_REPLY=$out
}

# Set one semantic role from a raw color token. Leaves the role unchanged when
# the token is empty or invalid.
canopy_set_role_color() {
  local role="$1" raw="${2:-}" fzf_val ansi_val
  canopy_color_to_fzf "$raw"
  fzf_val=$CANOPY_REPLY
  [[ -n "$fzf_val" ]] || return 1
  case "$role" in
    accent)
      CANOPY_COLOR_ACCENT_FZF=$fzf_val
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] && CANOPY_COLOR_ACCENT_ANSI=$ansi_val
      ;;
    active)
      CANOPY_COLOR_ACTIVE_FZF=$fzf_val
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] && CANOPY_COLOR_ACTIVE_ANSI=$ansi_val
      ;;
    attention)
      CANOPY_COLOR_ATTENTION_FZF=$fzf_val
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] && CANOPY_COLOR_ATTENTION_ANSI=$ansi_val
      ;;
    error)
      CANOPY_COLOR_ERROR_FZF=$fzf_val
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] && CANOPY_COLOR_ERROR_ANSI=$ansi_val
      ;;
    muted)
      CANOPY_COLOR_MUTED_FZF=$fzf_val
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] && CANOPY_COLOR_MUTED_ANSI=$ansi_val
      ;;
    border)
      CANOPY_COLOR_BORDER_FZF=$fzf_val
      ;;
    path|guide|folder|session|icon-blue|icon-yellow|icon-red|icon-cyan|icon-purple|icon-neutral)
      canopy_color_to_ansi "$raw"; ansi_val=$CANOPY_REPLY
      [[ -n "$ansi_val" ]] || return 1
      case "$role" in
        path) CANOPY_COLOR_PATH_ANSI=$ansi_val ;;
        guide) CANOPY_COLOR_GUIDE_ANSI=$ansi_val ;;
        folder) CANOPY_COLOR_FOLDER_ANSI=$ansi_val ;;
        session) CANOPY_COLOR_SESSION_ANSI=$ansi_val ;;
        icon-blue) CANOPY_COLOR_ICON_BLUE_ANSI=$ansi_val ;;
        icon-yellow) CANOPY_COLOR_ICON_YELLOW_ANSI=$ansi_val ;;
        icon-red) CANOPY_COLOR_ICON_RED_ANSI=$ansi_val ;;
        icon-cyan) CANOPY_COLOR_ICON_CYAN_ANSI=$ansi_val ;;
        icon-purple) CANOPY_COLOR_ICON_PURPLE_ANSI=$ansi_val ;;
        icon-neutral) CANOPY_COLOR_ICON_NEUTRAL_ANSI=$ansi_val ;;
      esac
      ;;
    fg)
      CANOPY_COLOR_FG_FZF=$fzf_val
      ;;
    selection-bg)
      CANOPY_COLOR_SELECTION_BG=$fzf_val
      ;;
    selection-fg)
      CANOPY_COLOR_SELECTION_FG=$fzf_val
      ;;
    *) return 1 ;;
  esac
  return 0
}

canopy_apply_palette() {
  CANOPY_THEME_LIGHT=$1
  canopy_set_role_color accent "$2"
  canopy_set_role_color active "$3"
  canopy_set_role_color attention "$4"
  canopy_set_role_color error "$5"
  canopy_set_role_color muted "$6"
  canopy_set_role_color selection-bg "$7"
  canopy_set_role_color border "$8"
  CANOPY_COLOR_BG_HEX=${9:-}
  [[ -z "${10:-}" ]] || canopy_set_role_color fg "${10}"
  [[ -z "${11:-}" ]] || canopy_set_role_color selection-fg "${11}"
}

# Normalize a theme name into CANOPY_REPLY. Returns 0 when recognized, 1 (with
# CANOPY_REPLY=ansi) when empty or unknown.
canopy_theme_normalize() {
  local name="${1:-}"
  name=${name#"${name%%[![:space:]]*}"}
  name=${name%"${name##*[![:space:]]}"}
  name=${name,,}
  name=${name//_/-}
  case "$name" in
    catppuccin) name=catppuccin-mocha ;;
    gruvbox) name=gruvbox-dark ;;
    tokyo-night-light) name=tokyo-night-day ;;
  esac
  case "$name" in
    ansi|fixed|mono|\
    catppuccin-mocha|catppuccin-macchiato|catppuccin-frappe|catppuccin-latte|\
    tokyo-night|tokyo-night-storm|tokyo-night-day|\
    dracula|nord|gruvbox-dark|gruvbox-light|\
    github-dark|github-light|\
    rose-pine|rose-pine-moon|rose-pine-dawn|\
    kanagawa|everforest|one-dark|\
    solarized-dark|solarized-light)
      CANOPY_REPLY=$name
      return 0
      ;;
  esac
  CANOPY_REPLY=ansi
  return 1
}

canopy_theme_preset() {
  local preset="$1"
  canopy_theme_fixed
  CANOPY_THEME=$preset
  case "$preset" in
    catppuccin-mocha) canopy_apply_palette 0 '#89b4fa' '#a6e3a1' '#f9e2af' '#f38ba8' '#a6adc8' '#313244' '#45475a' '#1e1e2e' ;;
    catppuccin-macchiato) canopy_apply_palette 0 '#8aadf4' '#a6da95' '#eed49f' '#ed8796' '#a5adcb' '#363a4f' '#494d64' '#24273a' ;;
    catppuccin-frappe) canopy_apply_palette 0 '#8caaee' '#a6d189' '#e5c890' '#e78284' '#a5adce' '#414559' '#51576d' '#303446' ;;
    catppuccin-latte) canopy_apply_palette 1 '#1e66f5' '#40a02b' '#df8e1d' '#d20f39' '#5c5f77' '#ccd0da' '#bcc0cc' '#eff1f5' ;;
    tokyo-night) canopy_apply_palette 0 '#7aa2f7' '#9ece6a' '#e0af68' '#f7768e' '#9aa5ce' '#292e42' '#3b4261' '#1a1b26' ;;
    tokyo-night-storm) canopy_apply_palette 0 '#7aa2f7' '#9ece6a' '#e0af68' '#f7768e' '#9aa5ce' '#2f3549' '#3b4261' '#24283b' ;;
    tokyo-night-day) canopy_apply_palette 1 '#2e7de9' '#587539' '#8c6c3e' '#f52a65' '#6172b0' '#c4c8da' '#a8aecb' '#e1e2e7' ;;
    dracula) canopy_apply_palette 0 '#bd93f9' '#50fa7b' '#ffb86c' '#ff5555' '#6272a4' '#44475a' '#6272a4' '#282a36' '#f8f8f2' '#f8f8f2' ;;
    nord) canopy_apply_palette 0 '#88c0d0' '#a3be8c' '#ebcb8b' '#bf616a' '#9aa5b8' '#434c5e' '#4c566a' '#2e3440' ;;
    gruvbox-dark) canopy_apply_palette 0 '#83a598' '#b8bb26' '#fabd2f' '#fb4934' '#a89984' '#3c3836' '#504945' '#282828' ;;
    gruvbox-light) canopy_apply_palette 1 '#076678' '#79740e' '#b57614' '#9d0006' '#665c54' '#ebdbb2' '#d5c4a1' '#fbf1c7' ;;
    github-dark) canopy_apply_palette 0 '#58a6ff' '#3fb950' '#d29922' '#f85149' '#8b949e' '#30363d' '#30363d' '#0d1117' ;;
    github-light) canopy_apply_palette 1 '#0969da' '#1a7f37' '#9a6700' '#cf222e' '#57606a' '#dde3ea' '#d0d7de' '#ffffff' ;;
    rose-pine) canopy_apply_palette 0 '#c4a7e7' '#9ccfd8' '#f6c177' '#eb6f92' '#908caa' '#403d52' '#403d52' '#191724' ;;
    rose-pine-moon) canopy_apply_palette 0 '#c4a7e7' '#9ccfd8' '#f6c177' '#eb6f92' '#908caa' '#44415a' '#56526e' '#232136' ;;
    rose-pine-dawn) canopy_apply_palette 1 '#286983' '#56949f' '#ea9d34' '#b4637a' '#797593' '#dfdad9' '#cecacd' '#faf4ed' ;;
    kanagawa) canopy_apply_palette 0 '#7e9cd8' '#98bb6c' '#e6c384' '#e46876' '#9cabca' '#363646' '#54546d' '#1f1f28' ;;
    everforest) canopy_apply_palette 0 '#7fbbb3' '#a7c080' '#dbbc7f' '#e67e80' '#9da9a0' '#3d484d' '#4f585e' '#2d353b' ;;
    one-dark) canopy_apply_palette 0 '#61afef' '#98c379' '#e5c07b' '#e06c75' '#848b98' '#3e4451' '#4b5263' '#282c34' ;;
    solarized-dark) canopy_apply_palette 0 '#268bd2' '#859900' '#b58900' '#dc322f' '#93a1a1' '#0f4250' '#586e75' '#002b36' ;;
    solarized-light) canopy_apply_palette 1 '#268bd2' '#859900' '#b58900' '#dc322f' '#586e75' '#e6dfca' '#93a1a1' '#fdf6e3' ;;
    *) return 1 ;;
  esac
}

canopy_theme_resolve() {
  local raw_theme='' theme status_style='' active_border='' pane_border=''
  local message_style='' message_cmd='' selection_background='' selection_luma
  local opt_name opt_val bg_token
  local ov_accent='' ov_active='' ov_attention='' ov_error='' ov_muted=''
  local ov_border='' ov_sel_bg='' ov_sel_fg='' ov_fg='' ov_sidebar_bg=''
  local ov_header_bg='' ov_footer_bg='' ov_preview_bg='' ov_sidebar_border=''
  local ov_path='' ov_guide='' ov_folder='' ov_session=''
  local ov_icon_blue='' ov_icon_yellow='' ov_icon_red='' ov_icon_cyan=''
  local ov_icon_purple='' ov_icon_neutral=''

  if [[ "${CANOPY_THEME_FROZEN:-0}" == 1 && -n "${CANOPY_COLOR_ACCENT_FZF:-}" ]]; then
    return 0
  fi

  # One batched tmux call collects every tmux style and Canopy theme option.
  while IFS=' ' read -r opt_name opt_val; do
    if [[ "$opt_val" == \"*\" && ${#opt_val} -ge 2 ]]; then
      opt_val=${opt_val:1:${#opt_val}-2}
      opt_val=${opt_val//\\\"/\"}
      opt_val=${opt_val//\\\\/\\}
    fi
    case "$opt_name" in
      status-style) status_style=$opt_val ;;
      pane-active-border-style) active_border=$opt_val ;;
      pane-border-style) pane_border=$opt_val ;;
      message-style) message_style=$opt_val ;;
      message-command-style) message_cmd=$opt_val ;;
      @tmux-canopy-theme) raw_theme=$opt_val ;;
      @tmux-canopy-selection-background) selection_background=$opt_val ;;
      @tmux-canopy-color-accent) ov_accent=$opt_val ;;
      @tmux-canopy-color-active) ov_active=$opt_val ;;
      @tmux-canopy-color-attention) ov_attention=$opt_val ;;
      @tmux-canopy-color-error) ov_error=$opt_val ;;
      @tmux-canopy-color-muted) ov_muted=$opt_val ;;
      @tmux-canopy-color-border) ov_border=$opt_val ;;
      @tmux-canopy-color-selection-bg) ov_sel_bg=$opt_val ;;
      @tmux-canopy-color-selection-fg) ov_sel_fg=$opt_val ;;
      @tmux-canopy-color-sidebar-bg) ov_sidebar_bg=$opt_val ;;
      @tmux-canopy-color-fg) ov_fg=$opt_val ;;
      @tmux-canopy-color-header-bg) ov_header_bg=$opt_val ;;
      @tmux-canopy-color-footer-bg) ov_footer_bg=$opt_val ;;
      @tmux-canopy-color-preview-bg) ov_preview_bg=$opt_val ;;
      @tmux-canopy-color-sidebar-border) ov_sidebar_border=$opt_val ;;
      @tmux-canopy-color-path) ov_path=$opt_val ;;
      @tmux-canopy-color-guide) ov_guide=$opt_val ;;
      @tmux-canopy-color-folder) ov_folder=$opt_val ;;
      @tmux-canopy-color-session) ov_session=$opt_val ;;
      @tmux-canopy-color-icon-blue) ov_icon_blue=$opt_val ;;
      @tmux-canopy-color-icon-yellow) ov_icon_yellow=$opt_val ;;
      @tmux-canopy-color-icon-red) ov_icon_red=$opt_val ;;
      @tmux-canopy-color-icon-cyan) ov_icon_cyan=$opt_val ;;
      @tmux-canopy-color-icon-purple) ov_icon_purple=$opt_val ;;
      @tmux-canopy-color-icon-neutral) ov_icon_neutral=$opt_val ;;
    esac
  done < <(
    tmux show-options -g status-style \; \
      show-options -g pane-active-border-style \; \
      show-options -g pane-border-style \; \
      show-options -g message-style \; \
      show-options -g message-command-style \; \
      show-options -gq @tmux-canopy-theme \; \
      show-options -gq @tmux-canopy-selection-background \; \
      show-options -gq @tmux-canopy-color-accent \; \
      show-options -gq @tmux-canopy-color-active \; \
      show-options -gq @tmux-canopy-color-attention \; \
      show-options -gq @tmux-canopy-color-error \; \
      show-options -gq @tmux-canopy-color-muted \; \
      show-options -gq @tmux-canopy-color-border \; \
      show-options -gq @tmux-canopy-color-selection-bg \; \
      show-options -gq @tmux-canopy-color-selection-fg \; \
      show-options -gq @tmux-canopy-color-sidebar-bg \; \
      show-options -gq @tmux-canopy-color-fg \; \
      show-options -gq @tmux-canopy-color-header-bg \; \
      show-options -gq @tmux-canopy-color-footer-bg \; \
      show-options -gq @tmux-canopy-color-preview-bg \; \
      show-options -gq @tmux-canopy-color-sidebar-border \; \
      show-options -gq @tmux-canopy-color-path \; \
      show-options -gq @tmux-canopy-color-guide \; \
      show-options -gq @tmux-canopy-color-folder \; \
      show-options -gq @tmux-canopy-color-session \; \
      show-options -gq @tmux-canopy-color-icon-blue \; \
      show-options -gq @tmux-canopy-color-icon-yellow \; \
      show-options -gq @tmux-canopy-color-icon-red \; \
      show-options -gq @tmux-canopy-color-icon-cyan \; \
      show-options -gq @tmux-canopy-color-icon-purple \; \
      show-options -gq @tmux-canopy-color-icon-neutral 2>/dev/null || true
  )

  canopy_theme_normalize "$raw_theme" || true
  theme=$CANOPY_REPLY

  if [[ "$theme" == mono ]]; then
    canopy_theme_fixed
    CANOPY_THEME=mono
    return 0
  fi

  if [[ "$theme" == fixed ]]; then
    canopy_theme_fixed
    return 0
  fi

  if [[ "$theme" != ansi ]]; then
    canopy_theme_preset "$theme"
  else
    # ansi: inherit with per-slot fallbacks to the fixed palette.
    canopy_theme_fixed
    CANOPY_THEME=ansi

    # Status background is the best hint of a dark or light terminal when it is
    # a real theme background (hex or 256-color >= 16, not stock tmux bg=green).
    # mode-style is not an accent: its fg contrasts with the highlight itself.
    CANOPY_BG_LUMA=
    CANOPY_FG_CONTRAST=0 canopy_first_style_color bg "$status_style"
    bg_token=$CANOPY_REPLY
    if [[ "$bg_token" == \#* ]] || \
       { [[ "$bg_token" =~ ^[0-9]+$ ]] && (( 10#$bg_token >= 16 )); }; then
      canopy_color_luma "$bg_token"
      CANOPY_BG_LUMA=$CANOPY_REPLY
      canopy_color_to_hex "$bg_token" && CANOPY_COLOR_BG_HEX=$CANOPY_REPLY
    fi
    if [[ -n "$CANOPY_BG_LUMA" ]]; then
      if (( CANOPY_BG_LUMA < 450 )); then
        CANOPY_THEME_LIGHT=0
        CANOPY_COLOR_MUTED_FZF='#e6e6e6'
        CANOPY_COLOR_MUTED_ANSI=$'\033[38;2;230;230;230m'
      else
        CANOPY_THEME_LIGHT=1
        CANOPY_COLOR_MUTED_FZF='#3a3a3a'
        CANOPY_COLOR_MUTED_ANSI=$'\033[38;2;58;58;58m'
      fi
    fi

    canopy_first_style_color fg "$active_border" "$status_style" "$message_style"
    if [[ -n "$CANOPY_REPLY" ]]; then
      CANOPY_COLOR_ACCENT_FZF=$CANOPY_REPLY
      canopy_color_to_ansi "$CANOPY_REPLY"
      CANOPY_COLOR_ACCENT_ANSI=$CANOPY_REPLY
    fi

    canopy_first_style_color fg "$active_border"
    if [[ -n "$CANOPY_REPLY" ]]; then
      CANOPY_COLOR_ACTIVE_FZF=$CANOPY_REPLY
      canopy_color_to_ansi "$CANOPY_REPLY"
      CANOPY_COLOR_ACTIVE_ANSI=$CANOPY_REPLY
    fi

    canopy_first_style_color fg "$message_style" "$message_cmd"
    if [[ -n "$CANOPY_REPLY" ]]; then
      CANOPY_COLOR_ATTENTION_FZF=$CANOPY_REPLY
      canopy_color_to_ansi "$CANOPY_REPLY"
      CANOPY_COLOR_ATTENTION_ANSI=$CANOPY_REPLY
    fi

    # Stock tmux uses bg=green; inheriting that makes selection neon. Prefer
    # truecolor / 256-color status backgrounds from real themes only, and lift
    # very dark or shade very light inherited backgrounds so selection shows.
    if [[ "$bg_token" == \#* ]]; then
      CANOPY_COLOR_SELECTION_BG=$bg_token
      if [[ -n "$CANOPY_BG_LUMA" ]]; then
        if (( CANOPY_BG_LUMA < 180 )); then
          canopy_lift_dark_hex "$CANOPY_COLOR_SELECTION_BG"
          CANOPY_COLOR_SELECTION_BG=$CANOPY_REPLY
        elif (( CANOPY_BG_LUMA > 820 )); then
          canopy_darken_light_hex "$CANOPY_COLOR_SELECTION_BG"
          CANOPY_COLOR_SELECTION_BG=$CANOPY_REPLY
        fi
      fi
    elif [[ "$bg_token" =~ ^[0-9]+$ ]] && (( 10#$bg_token >= 16 )); then
      CANOPY_COLOR_SELECTION_BG=$bg_token
      if [[ -n "$CANOPY_BG_LUMA" ]]; then
        if (( CANOPY_BG_LUMA < 180 )); then
          CANOPY_COLOR_SELECTION_BG=237
        elif (( CANOPY_BG_LUMA > 820 )); then
          CANOPY_COLOR_SELECTION_BG=252
        fi
      fi
    fi

    # A border is a line. It may be close to the background and still be the
    # right color; the contrast filter is for text.
    CANOPY_FG_CONTRAST=0 canopy_first_style_color fg "$pane_border"
    if [[ -n "$CANOPY_REPLY" ]]; then
      CANOPY_COLOR_BORDER_FZF=$CANOPY_REPLY
    fi
  fi

  # Explicit per-role user overrides layer on top of ansi and named presets,
  # and are never altered by inherited selection-background luma adjustments.
  canopy_set_role_color accent "$ov_accent" || true
  canopy_set_role_color active "$ov_active" || true
  canopy_set_role_color attention "$ov_attention" || true
  canopy_set_role_color error "$ov_error" || true
  canopy_set_role_color muted "$ov_muted" || true
  canopy_set_role_color border "$ov_border" || true
  canopy_set_role_color fg "$ov_fg" || true
  canopy_set_role_color selection-fg "$ov_sel_fg" || true
  if canopy_set_role_color selection-bg "$ov_sel_bg" || \
     canopy_set_role_color selection-bg "$selection_background"; then
    CANOPY_SELECTION_EXPLICIT=1
  fi
  if [[ -n "$ov_sel_bg" || -n "$selection_background" ]] && (( CANOPY_SELECTION_EXPLICIT == 1 )); then
    canopy_color_luma "$CANOPY_COLOR_SELECTION_BG"
    selection_luma=$CANOPY_REPLY
    # If ansi had no status bg hint, let a bright explicit selection bar inform
    # light-mode contrast when muted was not explicitly overridden.
    if [[ "$theme" == ansi && -z "${CANOPY_BG_LUMA:-}" && -n "$selection_luma" && "$selection_luma" -ge 700 ]]; then
      CANOPY_THEME_LIGHT=1
      if [[ -z "$ov_muted" ]]; then
        CANOPY_COLOR_MUTED_FZF='#3a3a3a'
        CANOPY_COLOR_MUTED_ANSI=$'\033[38;2;58;58;58m'
      fi
    fi
  fi
  canopy_derive_sidebar_colors "$ov_sidebar_bg" "$ov_header_bg" "$ov_footer_bg" \
    "$ov_preview_bg" "$ov_sidebar_border"
  canopy_finalize_component_colors "$ov_path" "$ov_guide" "$ov_folder" "$ov_session" \
    "$ov_icon_blue" "$ov_icon_yellow" "$ov_icon_red" "$ov_icon_cyan" \
    "$ov_icon_purple" "$ov_icon_neutral" "$ov_muted"
}

# Export resolved colors for child processes (fzf reloads, awk).
canopy_theme_export() {
  export CANOPY_THEME CANOPY_THEME_LIGHT \
    CANOPY_COLOR_FG_FZF \
    CANOPY_COLOR_ACCENT_FZF CANOPY_COLOR_ACTIVE_FZF \
    CANOPY_COLOR_ATTENTION_FZF CANOPY_COLOR_ERROR_FZF \
    CANOPY_COLOR_MUTED_FZF CANOPY_COLOR_BORDER_FZF \
    CANOPY_COLOR_SELECTION_BG CANOPY_COLOR_SELECTION_FG \
    CANOPY_COLOR_SIDEBAR_BG_FZF CANOPY_COLOR_HEADER_BG_FZF \
    CANOPY_COLOR_FOOTER_BG_FZF CANOPY_COLOR_PREVIEW_BG_FZF \
    CANOPY_COLOR_SIDEBAR_BORDER_FZF \
    CANOPY_COLOR_ACCENT_ANSI CANOPY_COLOR_ACTIVE_ANSI \
    CANOPY_COLOR_ATTENTION_ANSI CANOPY_COLOR_ERROR_ANSI \
    CANOPY_COLOR_MUTED_ANSI \
    CANOPY_COLOR_PATH_ANSI CANOPY_COLOR_GUIDE_ANSI \
    CANOPY_COLOR_FOLDER_ANSI CANOPY_COLOR_SESSION_ANSI \
    CANOPY_COLOR_ICON_BLUE_ANSI CANOPY_COLOR_ICON_YELLOW_ANSI \
    CANOPY_COLOR_ICON_RED_ANSI CANOPY_COLOR_ICON_CYAN_ANSI \
    CANOPY_COLOR_ICON_PURPLE_ANSI CANOPY_COLOR_ICON_NEUTRAL_ANSI \
    CANOPY_SELECTION_EXPLICIT
}

canopy_theme_freeze() {
  canopy_theme_resolve
  canopy_theme_export
  export CANOPY_THEME_FROZEN=1
}
