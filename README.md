# tmux-siderail

Add modules to tmux's native `side-status` tree. Siderail uses tmux formats
for rendering and keeps the existing window and session click targets.
It creates no panes, starts no daemon and needs no fzf.

Requires Bash and a tmux build with `side-status` (tested on 3.9-rc).
The default is manual pane badges. All other modules are opt-in.

![Captured sidebar showing a sync warning, two panes and a failed task](docs/sidebar.svg)

The preview reproduces five rows from the rendered test grid. The test
uses a sample footer and an intentionally failed command.

## Quick start

Add these lines before TPM starts, reload your configuration and press
**prefix + I**. Load Siderail after any theme that sets `side-status-format`.

```tmux
set -g side-status left
set -g side-status-width 28
set -g @siderail_before_modules 'sync manual'
set -g @siderail_after_modules 'splits'
set -g @siderail_header_modules 'mode'
set -g @siderail_session_modules 'clients'
set -g @plugin 'jonmosco/tmux-siderail'
```

For a local checkout replace the plugin line with
`run-shell '~/repos/tmux-siderail/siderail.tmux'`. Reload after changing
the module lists. Each list accepts space-separated names in display order.
Set a list to `''` to disable it. Duplicate names in one list appear once.

| Module | Recommended slot | What appears |
| --- | --- | --- |
| `manual` | before | Each pane's badge in pane order |
| `sync` | before | `SYNC` when synchronize-panes is on |
| `splits` | after | `[N]` when the window has multiple panes |
| `mode` | header | `PREFIX`, `COPY`, `MODE` or `NORMAL` for this client |
| `clients` | session | Attached count above one on native session headers |

The default tree shows session headers only with multiple sessions. Client
counts update on the next native redraw, which can lag after attachment.
The optional `@siderail_footer_modules` row follows the list, so it can
appear above the bottom edge of a short tree.

## Diagnostics and narrow layouts

Run `./siderail.tmux doctor` inside tmux to inspect the installation, current
session width, available modules and configured lists without changing them.
A missing module stays blank until its plugin registers a definition.
Reload after editing lists. The report describes configuration, so a module
can be listed even when the theme omits its slot.

Choose which modules get priority on a narrow sidebar. These optional
lists take effect **below** the configured width (default 20). Unspecified
lists keep their normal layout. An empty compact list hides that slot.

```tmux
set -g @siderail_compact_width 20
set -g @siderail_compact_before_modules 'sync manual'
set -g @siderail_compact_after_modules 'task'
```

## Try a badge

Run these commands in a tmux pane, one at a time.

```sh
tmux set -p @siderail_badge '◆'
tmux set -pu @siderail_badge
```

Use short, trusted symbols. Never pass prompts or raw tool output as badges.

## Add an external module

This module shows a pane count even for single-pane windows. Put its
definition in tmux.conf or in a separate TPM plugin.

```tmux
set -g @siderail_module_mycount ' (#{window_panes})'
set -g @siderail_after_modules 'mycount'
```

See [the module guide](MODULES.md) for the interface. To try the two
standalone examples from a local checkout, use these settings instead.

```tmux
set -g @siderail_after_modules 'splits git task'
run-shell '~/repos/tmux-siderail/examples/git.tmux'
run-shell '~/repos/tmux-siderail/examples/task.tmux'
```

From a pane in a Git repository, run the following as needed.

```sh
~/repos/tmux-siderail/examples/git-refresh
~/repos/tmux-siderail/examples/task make test
```

- Git shows `GIT` or `GIT*` for the active pane's last clean or dirty
  snapshot. Run the refresh command after changes. The signal hides on
  directory mismatch. No Git command runs during redraw.
- Task shows `RUN` during a wrapped command, `FAIL` on failure and nothing
  on success. Failure in any split takes priority. The wrapper returns the
  command's exit code. Run another task or clear a stranded signal with
  `tmux set -pu @task_state`.

## Themes and removal

Siderail decorates every literal `#I:#W` in the global format. For custom
layouts use `#{@siderail_slot}` and `#{@siderail_after_slot}` around the
window label inside its range. Use `#{@siderail_session_slot}` in a session
row. Any explicit marker disables automatic insertion for the whole template.
Templates without markers or the literal label and session-local overrides
are left alone.

If a different theme replaces the installed format, run
`./siderail.tmux reinstall` from the checkout to adopt it. To remove Siderail,
run `./siderail.tmux unload` inside tmux before removing the plugin line.
It restores the saved template only if the installed format still matches.
Remove example definitions separately with `./examples/task.tmux unload`
and `./examples/git.tmux unload`. Configuration and pane data stay yours.

## Development

Use a side-status capable tmux on PATH and a UTF-8 locale. The tests use
disposable servers. The module suite needs Git.

```sh
shellcheck -x siderail.tmux tests/*.sh examples/*
bash tests/smoke.sh
bash tests/modules.sh
bash tests/scale.sh
```

Set `TPM_DIR` to the absolute path of a local TPM checkout for the scale
test to load Siderail through TPM. CI builds upstream tmux at `226c9643`
(next-3.9). The scale test scrolls a right sidebar across 101 windows.
For a fresh grid capture, run `SIDERAIL_CAPTURE=/tmp/sidebar.txt bash tests/modules.sh`.
See [architecture](ARCHITECTURE.md) and [roadmap](ROADMAP.md) for planned
agent support.

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
