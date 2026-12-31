# tmux-siderail

Siderail adds pane badges to the native tmux `side-status` tree. It keeps tmux
in charge of layout, scrolling and mouse bindings. It creates no panes and
runs no background process.

**Early prototype.** Requires Bash and tmux with `side-status` (tested on
3.9-rc). Badges are supplied manually or by another tool. Automatic agent
detection is planned.

## Install with TPM

Add these lines before TPM starts, reload your configuration, then press
**prefix + I**.

```tmux
set -g side-status left
set -g side-status-width 26
set -g @plugin 'jonmosco/tmux-siderail'
```

For a local checkout, replace the plugin line with
`run-shell '~/repos/tmux-siderail/siderail.tmux'`.

## Try a badge

From inside a tmux pane, mark its window as needing attention.

```sh
tmux set-option -p @siderail_badge '◆'
```

Clear it when done.

```sh
tmux set-option -pu @siderail_badge
```

Siderail inserts badges before every literal `#I:#W` in the global
`side-status-format`. Multiple badges appear in pane order. Custom formats
without that token and session-local overrides are left alone. Use short,
trusted symbols for badges. Avoid passing agent output or prompts directly.

To remove Siderail, remove its plugin line and restore your previous global
format. If you used the tmux default, run `tmux set-option -gu side-status-format`.

## Development

Run `bash tests/smoke.sh` to check format expansion on an isolated server.
See [the roadmap](ROADMAP.md) for the next milestones.
