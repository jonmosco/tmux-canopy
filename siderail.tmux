#!/usr/bin/env bash
# Decorate the native window rows without changing visibility or bindings.
set -eu

format=$(tmux show-options -gv side-status-format 2>/dev/null) || {
    printf '%s\n' 'Siderail requires tmux with side-status support.' >&2
    exit 0
}
case "$format" in
    *'#{@siderail_badge}'*) exit 0 ;;
    *'#I:#W'*) ;;
    *) exit 0 ;;
esac

# Read each pane's badge, including panes behind the active pane.
marker='#I:#W'
row='#{P:#{?@siderail_badge,#{@siderail_badge} ,}}#I:#W'
tmux set-option -g side-status-format "${format//"$marker"/"$row"}"
