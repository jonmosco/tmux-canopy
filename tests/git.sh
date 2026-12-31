#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
unset TMUX TMUX_PANE
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux kill-server 2>/dev/null || :; rm -rf "$dir"' EXIT
repo="$dir/test repo"
git init -q -b main "$repo"
git -C "$repo" config user.name Test
git -C "$repo" config user.email test@example.invalid
git -C "$repo" config commit.gpgSign false
git -C "$repo" config core.hooksPath /dev/null
echo baseline > "$repo/file"
git -C "$repo" add file
git -C "$repo" commit -qm baseline
git -C "$repo" branch upstream
git -C "$repo" branch -q --set-upstream-to upstream
git -C "$repo" commit --allow-empty -qm second
echo modified >> "$repo/file"
touch "$repo/staged" "$repo/one" "$repo/two"
git -C "$repo" add staged
tmux -f /dev/null new-session -d -s test -n other 'sleep 90'
pane=$(tmux new-window -dP -F '#{pane_id}' -n project -c "$repo" 'sleep 90')
tmux set-hook -g 'session-window-changed[3]' 'set -g @unrelated yes'
tmux set -g @siderail_git_auto on
./examples/git.tmux
./examples/git.tmux
tmux select-window -t test:project
wait_state() {
    local i result
    for ((i=0;i<60;i++)); do
        result=$(tmux display -p -t "$pane" '#{@siderail_git_branch} #{@siderail_git_modified} #{@siderail_git_staged} #{@siderail_git_untracked} #{@siderail_git_ahead} #{@siderail_git_behind}')
        if [[ $result == "$1" ]]; then return 0; fi
        sleep 0.05
    done
    echo "Expected $1, got $result" >&2
    exit 1
}
wait_state 'main 1 1 2 1 0'
[[ $(tmux show -gv @unrelated) == yes ]]
touch "$repo/three"
tmux set-hook -R -t "$pane" pane-command-finished
wait_state 'main 1 1 3 1 0'
git -C "$repo" checkout -q --detach
./examples/git-refresh "$pane"
wait_state 'detached 1 1 3 - -'
tmux set-hook -g 'window-pane-changed[842]' 'display-message keep'
./examples/git.tmux unload
[[ -z $(tmux show -gqv 'session-window-changed[842]') ]]
[[ $(tmux show -gqv 'window-pane-changed[842]') == *keep* ]]
[[ $(tmux show -gqv 'session-window-changed[3]') == *unrelated* ]]
echo 'Siderail Git event tests passed'
