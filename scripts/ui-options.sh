#!/usr/bin/env bash
# Shared by the preflight parser and the real UI. Paths are expanded by a
# known POSIX shell from environment data, never embedded in fzf bind syntax.
# shellcheck disable=SC1091
source "${BASH_SOURCE[0]%/*}/launch-lib.sh"
# shellcheck disable=SC1091
source "${BASH_SOURCE[0]%/*}/theme-lib.sh"
# shellcheck disable=SC2016 # These variables expand in fzf's action shell.
sidebar_ui_options() {
  local pane="${1:-${TMUX_PANE:-}}" preview_mode preview_height selection_style pane_height preview_window fzf_colors theme selection_background icon_theme
  local sidebar_bg header_bg footer_bg preview_bg sidebar_border
  local inspector_mode agents_enabled agents_format preview_label=' Terminal preview '
  local source_cmd='"$TMUX_CANOPY_ROOT/scripts/sidebar-source"'
  local action_cmd='"$TMUX_CANOPY_ROOT/scripts/sidebar-action"'
  local preview_cmd='"$TMUX_CANOPY_ROOT/scripts/sidebar-preview"'
  local help_cmd='"$TMUX_CANOPY_ROOT/scripts/help"'
  local filter_cmd='"$TMUX_CANOPY_ROOT/scripts/tree-filter"'
  local switcher_cmd='"$TMUX_CANOPY_ROOT/scripts/quick-switch"'
  local jump_cmd='"$TMUX_CANOPY_ROOT/scripts/jump-current"'
  local jump_agent_cmd='"$TMUX_CANOPY_ROOT/scripts/jump-agent"'
  local popup_cmd='"$TMUX_CANOPY_ROOT/scripts/preview-popup"'
  local animate_cmd='"$TMUX_CANOPY_ROOT/scripts/animate-frame"'
  local mode_cmd='"$TMUX_CANOPY_ROOT/scripts/preview-mode"'
  local accent border muted fg selection_fg solid_fg
  # fzf pauses its screen when a command keeps it waiting over a second, and
  # resuming leaves mouse tracking off and the tty echoing what Canopy sends
  # the sidebar (^T, ^R). Popups, menus and prompts wait on the user, so they
  # run detached; a prompt that changes the tree refreshes it when it closes.
  local detach='</dev/null >/dev/null 2>&1 &'
  local refresh='tmux send-keys -t "$TMUX_PANE" C-r'
  [[ "${TMUX_CANOPY_POPUP:-0}" == 1 ]] && refresh=':'
  local pane_flag=()
  [[ -n "$pane" ]] && pane_flag=(-t "$pane")
  agents_format="$(canopy_agents_format "${TMUX_CANOPY_CLIENT:-}")"
  IFS='|' read -r preview_mode preview_height selection_style pane_height appearance inspector_mode agents_enabled icon_theme < <(
    tmux display-message -p "${pane_flag[@]}" \
      "#{@tmux-canopy-preview}|#{@tmux-canopy-preview-height}|#{@tmux-canopy-selection-style}|#{pane_height}|#{@tmux_canopy_appearance}|#{@tmux_canopy_preview_mode}|$agents_format|#{@tmux_canopy_icon_theme}" 2>/dev/null || true
  )
  if canopy_preview_is_ssh_list "$inspector_mode"; then
    preview_label=' SSH list '
  elif [[ "$agents_enabled" == on ]]; then
    if canopy_preview_is_inspector "$inspector_mode"; then
      preview_label=' Agent inspector '
    elif canopy_preview_is_agent_list "$inspector_mode"; then
      preview_label=' Agent list '
    fi
  fi
  : "${preview_mode:=off}"
  : "${preview_height:=25%}"
  : "${selection_style:=subtle}"
  [[ "$pane_height" =~ ^[1-9][0-9]*$ ]] || pane_height=30
  preview_window="down,${preview_height},nowrap,noinfo,border-sharp,+0"
  if [[ "${TMUX_CANOPY_POPUP:-0}" == 1 ]]; then
    popup_cols=80
    read -r _rows popup_cols < <(stty size </dev/tty 2>/dev/null || echo "24 80")
    if [[ "$popup_cols" =~ ^[1-9][0-9]*$ ]] && ((popup_cols >= 100)); then
      preview_window="right,45%,nowrap,noinfo,border-sharp,+0"
    fi
  fi
  if [[ "$preview_mode" == off || ( "$preview_mode" == auto && "$pane_height" =~ ^[0-9]+$ && "$pane_height" -lt 28 ) ]]; then
    preview_window+=',hidden'
  fi
  canopy_theme_resolve
  theme=${CANOPY_THEME:-ansi}
  fg=${CANOPY_COLOR_FG_FZF:--1}
  accent=${CANOPY_COLOR_ACCENT_FZF:-6}
  border=${CANOPY_COLOR_BORDER_FZF:--1}
  # A pane-border color is a line, often too dark to read as text. Labels and
  # the scrollbar stay a mid gray; an explicit border color still draws the line.
  [[ "$border" != -1 ]] || border=${CANOPY_COLOR_MUTED_FZF:-245}
  muted=${CANOPY_COLOR_MUTED_FZF:-245}
  selection_background=${CANOPY_COLOR_SELECTION_BG:-236}
  selection_fg=${CANOPY_COLOR_SELECTION_FG:--1}
  sidebar_bg=${CANOPY_COLOR_SIDEBAR_BG_FZF:--1}
  header_bg=${CANOPY_COLOR_HEADER_BG_FZF:-$sidebar_bg}
  footer_bg=${CANOPY_COLOR_FOOTER_BG_FZF:-$sidebar_bg}
  preview_bg=${CANOPY_COLOR_PREVIEW_BG_FZF:-$sidebar_bg}
  sidebar_border=${CANOPY_COLOR_SIDEBAR_BORDER_FZF:-$border}
  [[ "$sidebar_border" != -1 ]] || sidebar_border=$border
  # Preserve source foreground colors, including application icons and notices.
  # The dock body, header, footer, and preview drawer share the theme-derived
  # tinted surface; fixed/mono themes keep the transparent terminal background.
  fzf_colors="fg:${fg},bg:${sidebar_bg},bg+:${sidebar_bg},list-bg:${sidebar_bg},gutter:${sidebar_bg},header:${fg},header-bg:${header_bg},footer:${fg},footer-bg:${footer_bg},info:-1,query:${fg},disabled:-1,preview-fg:${fg},preview-bg:${preview_bg},input-bg:${header_bg},border:${sidebar_border},label:${muted},scrollbar:${muted},preview-scrollbar:${muted},spinner:${accent},prompt:${accent},pointer:${accent}:bold,marker:${accent},hl:${accent}:bold,hl+:${accent}:bold"
  case "$selection_style" in
    solid)
      if [[ -n "${CANOPY_COLOR_SELECTION_FG:-}" ]]; then
        solid_fg=$CANOPY_COLOR_SELECTION_FG
      else
        canopy_solid_fg "$accent"
        solid_fg=$CANOPY_REPLY
      fi
      fzf_colors+=",bg+:${accent},fg+:${solid_fg},hl+:${solid_fg}:bold"
      ;;
    reverse) fzf_colors+=",fg+:${selection_fg}:reverse,hl+:${accent}:bold:reverse" ;;
    pointer) fzf_colors+=",fg+:${selection_fg}:regular" ;;
    *)
      fzf_colors+=",bg+:$selection_background,fg+:${selection_fg}:regular"
      ;;
  esac
  [[ "$theme" != mono ]] || fzf_colors='bw'
  : "${appearance:=classic}"
  # One accent cell on the current row. The gutter stays a space so the bar
  # does not repeat down the list. ASCII icons keep a plain marker.
  pointer='▌'
  if [[ "$icon_theme" == ascii ]]; then
    pointer='>'
  fi
  prompt='search › '; marker='●'; scrollbar='│'
  local activate_suffix='' jump_agent_bind="n:execute-silent($jump_agent_cmd)"
  local search_unbind="$CANOPY_SEARCH_UNBIND"
  # The footer sidebar-source stored for this load, or a search hint while
  # searching, so a refresh during a search keeps the hint.
  local footer_read='[ -n "$TMUX_CANOPY_STATE" ] || exit 0; f=; if [ -e "$TMUX_CANOPY_STATE.search" ]; then f="Esc clear   Enter focus"; elif [ -r "$TMUX_CANOPY_STATE.footer" ]; then IFS= read -r f < "$TMUX_CANOPY_STATE.footer"; fi'
  # Remember whether the selected row is the live content row. A focus change
  # jumps the pointer only while this stays 1; browsing elsewhere sets it to 0.
  local pointer_state='[ -n "$TMUX_CANOPY_STATE" ] || exit 0; p={3}; l=""; [ ! -r "$TMUX_CANOPY_STATE.focus" ] || IFS= read -r l < "$TMUX_CANOPY_STATE.focus"; if [ -n "$p" ] && [ "$p" = "$l" ]; then printf 1 > "$TMUX_CANOPY_STATE.pointer"; else printf 0 > "$TMUX_CANOPY_STATE.pointer"; fi'
  local footer_cmd="$footer_read"'; printf "change-footer:%s" "$f"'
  # Footer text is generated actions; the header may contain a user path, so
  # emit it last with fzf's literal, rest-of-action delimiter.
  local load_cmd="$footer_read"'; h=; [ ! -r "$TMUX_CANOPY_STATE.header" ] || IFS= read -r h < "$TMUX_CANOPY_STATE.header"; printf "change-footer(%s)+change-header:%s" "$f" "$h"'
  if [[ "${TMUX_CANOPY_POPUP:-0}" == 1 ]]; then
    activate_suffix='+accept'
    jump_agent_bind="n:execute-silent($jump_agent_cmd)+accept"
    search_unbind+=',q'
  fi
  local esc_cmd="disable-search+clear-query+hide-input+search()+rebind($search_unbind)+transform($action_cmd esc-action)"
  # shellcheck disable=SC2034 # Output array consumed by sidebar/preflight.
  SIDEBAR_FZF_ARGS=(
    --ansi --read0 --multi-line --no-wrap --no-hscroll --gap=0 --highlight-line
    --with-shell='/bin/sh -c'
    --color="$fzf_colors" --delimiter=$'\t' --with-nth=2 --nth=1..
    --no-sort --track --id-nth=3 --disabled --layout=reverse --border=none
    --gutter=' ' --scrollbar="$scrollbar"
    --footer-border=line --no-input --info=hidden --no-separator --prompt="$prompt" --pointer="$pointer" --marker="$marker" --header=' '
    --preview="$preview_cmd {1}" --preview-window="$preview_window"
    --preview-label="$preview_label" --preview-label-pos=2
    --bind='j:down,k:up'
    # The mouse wheel scrolls the view and leaves the selection where it is;
    # by default each wheel event would move the selection one row. A
    # one-line scroll-off keeps the wheel from dragging the selection until it
    # reaches the edge, while j/k still show a row of context there. When the
    # list cannot scroll, fzf moves the selection instead.
    --bind='scroll-up:offset-up,scroll-down:offset-down' --scroll-off=1
    --bind="ctrl-g:execute-silent($switcher_cmd $detach)"
    --bind="ctrl-o:bg-transform($jump_cmd)"
    --bind="focus:transform($pointer_state)"
    --bind="F:execute-silent($filter_cmd $detach)"
    --bind="ctrl-f:execute-silent($filter_cmd $detach)"
    # Explicit header text avoids reload-sync's stale input-header state and
    # the full-list redraws caused by toggling the input-header line count.
    --bind="load:+transform{[ -n \"\$TMUX_CANOPY_STATE\" ] && touch \"\$TMUX_CANOPY_STATE.ready\"; $load_cmd}"
    --bind="/:execute-silent([ -z \"\$TMUX_CANOPY_STATE\" ] || touch \"\$TMUX_CANOPY_STATE.search\")+show-input+enable-search+clear-query+unbind($search_unbind)+transform($footer_cmd)"
    --bind="esc:$esc_cmd"
    # Help owns a separate popup terminal; keep the current sidebar painted.
    --bind="?:execute-silent($help_cmd --context {1} $detach)"
    --bind="g:execute-silent($help_cmd --legend $detach)"
    # View changes must work even when the current view has no selectable row.
    --bind="1:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd view-tree)+reload-sync($source_cmd --stable)"
    --bind="2:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd view-processes)+reload-sync($source_cmd --stable)"
    --bind="3:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd view-buffers)+reload-sync($source_cmd --stable)"
    --bind="4:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd view-agents)+reload-sync($source_cmd --stable)"
    --bind="tab:transform($action_cmd view-toggle)"
    --bind="A:execute-silent($action_cmd toggle-agents)+transform($mode_cmd --label)+reload-sync($source_cmd --stable)+refresh-preview"
    --bind="f:execute-silent($action_cmd toggle-footer)+reload-sync($source_cmd --stable)"
    --bind="$jump_agent_bind"
    --bind="i:transform($mode_cmd --fzf)"
    --bind="a:execute-silent($action_cmd actions {1} $detach)"
    --bind="p:toggle-preview+transform($mode_cmd --label)"
    --bind="P:execute-silent($popup_cmd {1} $detach)"
    --bind="enter:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd activate {1} {3})$activate_suffix"
    --bind="double-click:execute-silent(rm -f \"\$TMUX_CANOPY_STATE.search\"; $action_cmd activate {1} {3})$activate_suffix"
    --bind="m:execute-silent($action_cmd move-toggle {1})+reload-sync($source_cmd --stable)"
    --bind="c:execute-silent($action_cmd move-cancel {1})+reload-sync($source_cmd --stable)"
    --bind="r:execute-silent(($action_cmd rename {1}; $refresh) $detach)"
    --bind=">:execute-silent($action_cmd send {1} $detach)"
    --bind="x:execute-silent($action_cmd delete {1})+reload-sync($source_cmd --stable)"
    --bind="u:execute-silent($action_cmd notification-clear {1})+reload-sync($source_cmd --stable)"
    --bind="U:execute-silent($action_cmd notifications-clear-all {1})+reload-sync($source_cmd --stable)"
    --bind="[:execute-silent($action_cmd resize-previous {1})"
    --bind="]:execute-silent($action_cmd resize-next {1})"
    --bind="w:execute-silent($action_cmd resize-cycle {1})"
    --bind="h:execute-silent($action_cmd collapse {1} {3})+reload-sync($source_cmd --stable)"
    --bind="left:execute-silent($action_cmd collapse {1} {3})+reload-sync($source_cmd --stable)"
    --bind="l:execute-silent($action_cmd expand {1})+reload-sync($source_cmd --stable)"
    --bind="right:execute-silent($action_cmd expand {1})+reload-sync($source_cmd --stable)"
    --bind="H:execute-silent($action_cmd collapse-all)+reload-sync($source_cmd --stable)"
    --bind="L:execute-silent($action_cmd expand-all)+reload-sync($source_cmd --stable)"
    --bind="s:execute-silent($action_cmd split-horizontal {1})+reload-sync($source_cmd --stable)"
    --bind="v:execute-silent($action_cmd split-vertical {1})+reload-sync($source_cmd --stable)"
    --bind="t:execute-silent($action_cmd create-window {1})+reload-sync($source_cmd --stable)"
    --bind="S:execute-silent($action_cmd create-session {1})+reload-sync($source_cmd --stable)"
    --bind="N:execute-silent(($action_cmd create-session-prompt {1}; $refresh) $detach)"
    --bind="z:execute-silent($action_cmd zoom {1})+reload-sync($source_cmd --stable)"
    --bind="b:execute-silent($action_cmd break-window {1})+reload-sync($source_cmd --stable)"
    --bind="ctrl-r:reload-sync($source_cmd --stable)+refresh-preview"
    --bind='ctrl-j:down,ctrl-k:up'
    --bind="ctrl-t:reload-sync($animate_cmd)"
    --bind='ctrl-q:abort'
  )
  if [[ "${TMUX_CANOPY_POPUP:-0}" == 1 ]]; then
    SIDEBAR_FZF_ARGS+=(
      --bind='q:abort'
      --bind="load:transform{[ -n \"\$TMUX_CANOPY_STATE\" ] && touch \"\$TMUX_CANOPY_STATE.ready\"; $load_cmd}"
      --bind="result-final:transform($action_cmd popup-focus)+unbind(result-final)"
    )
  else
    # vim-tmux-navigator forwards these keys to fzf instead of moving panes.
    # Ctrl-h is also Backspace in many terminals; search keeps text editing.
    SIDEBAR_FZF_ARGS+=(
      --bind="ctrl-h:transform(if [ -e \"\$TMUX_CANOPY_STATE.search\" ]; then printf backward-delete-char; else printf '%s' 'execute-silent(tmux select-pane -t \"\$TMUX_PANE\" -L)'; fi)"
      --bind='ctrl-l:execute-silent(tmux select-pane -t "$TMUX_PANE" -R)'
    )
  fi
}
