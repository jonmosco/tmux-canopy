# Pluggable side-status modules

See the [built-in module list](README.md#quick-start) for names and slots.
Native views reuse the before, after and session slots. The outline draws
its own pin and pane mark, and the alerts view includes flag symbols.
Git and task are standalone examples. The design alternatives and attention
features below describe future choices.

## Write a module

Pick a unique ID such as `acme_alert`. Register its trusted format in a
global session option. In a separate TPM plugin this can be a single command.

```sh
tmux set -g @sideboard_module_acme_alert '#{?#{==:#{@acme_state},warning},! ,}'
```

Add `acme_alert` to `@sideboard_before_modules` and reload Sideboard. Publish
a warning with `tmux set -w @acme_state warning`. Clear with
`tmux set -wu @acme_state`. Definition changes take effect on native
redraw. Do not overwrite another plugin's option on unload.

| Slot in @sideboard_<slot>_modules | Expansion context |
| --- | --- |
| before, after | Window and active pane, with explicit pane loops available |
| session | Each native session label, when present |
| header, footer | Current client at the top, after the native list or pinned at the bottom |

Include conditional spacing in the module. A footer expects a template
ending in a native newline. Set `@sideboard_footer_position bottom` to
center the row below the drawer. Header and footer use tmux truthiness, so a
single literal zero is hidden. Names of built-ins are reserved. Unknown
IDs expand to nothing. See [task](examples/task.tmux) for pane reduction
and [git](examples/git.tmux) for a path-scoped snapshot.

## What would earn space in the sidebar?

Start with information that helps someone choose a window or avoid a mistake.
At 26 columns the name matters more than a dashboard. An example with
optional modules enabled, omitting native tree branches and flags for clarity

```text
PREFIX
work
  SYNC 0:deploy [3]
  ? 1:review
  2:editor
  3:tests FAIL
personal (2 clients)
```

| Module | Placement | Behavior and cost |
| --- | --- | --- |
| splits | After name | Show [N] only for multiple panes. Native window_panes. |
| sync | Before name | Warn that synchronized input is enabled. Use the window option, distinguish it from a pane's current eligibility to receive input. |
| mode | Fixed header | Show prefix and copy mode for the invoking client and active pane. Never repeat prefix on every window. Reserve a row only by request. |
| clients | Session suffix | Show session_attached above one. No synthetic header for the single-session default. |
| task | Window suffix | A build wrapper publishes running, failed or clear per pane. Show failure first. An older job finishing must not clear a newer run. |
| git | Window suffix | Show dirty or ahead/behind for the active pane's repository. Use a shell integration or explicit refresh, keyed by path. Hide stale results after directory changes. |
| attention | Before name | Optional Canopy adapter projects one request signal per window. Reuse the validated reducer for counts and jumps. |

Use splits and sync as native examples. Use task as an independently
installed provider. Avoid repeating zoom, bell and activity where the theme
already includes window_flags. A compact layout can omit suffixes and keep
warnings. Keep actions separate from labels so native clicks still work.

## Three extension options

1. **Named tmux formats (recommended).** A plugin defines a global user
   option containing a format. The user lists module IDs in display order.
   Sideboard inserts stable slot references once. Native expansion handles
   context and missing definitions. Requires trusted format authors.
2. **Data-only providers.** A plugin sets a scoped option to a small enum
   on change. A trusted format maps known values to symbols. Ideal for
   asynchronous tools. Requires a mapping and freshness rules for each
   provider. Combine with option 1 for the task and attention modules.
3. **Executable discovery.** Search a directory and run scripts to obtain
   fragments. Flexible for existing scripts, but adds discovery, ordering,
   trust, timeout and caching concerns. Defer this. No script per row or
   per redraw.

## Module API v1

Only Sideboard edits side-status-format. The theme owns layout. A plugin may
be a few lines of tmux configuration or a separate TPM package. No central
list of known plugins, imports or changes to the composer are required.

```tmux
# Built-in overrides are trusted formats. Keep style changes local.
set -g @sideboard_override_splits '#{?#{>:#{window_panes},1}, (#{window_panes}),}'
set -g @sideboard_override_sync '#{?synchronize-panes,#[push-default]#[fg=red]S #[default]#[pop-default],}'

# User-selected order, read on Sideboard setup or reload
set -g @sideboard_before_modules 'sync manual'
set -g @sideboard_after_modules 'splits'
```

- Use `@sideboard_override_<id>` for a built-in and `@sideboard_module_<id>`
  for a third-party definition. Unset an override to restore inherited
  presentation. A single slot can use a shorter list at narrow widths via
  `@sideboard_compact_<slot>_modules`. Order and inclusion express priority.
- Window slots stay inside their native ranges. See the [README](README.md)
  for explicit markers and compact width settings.
- Accept lowercase IDs matching `[a-z][a-z0-9_]*`. Ignore repeated IDs
  within a slot after the first. Reject invalid lists before changing the
  installed configuration. Recommend author prefixes for external IDs.
- Compile built-ins inline and reference external formats indirectly,
  e.g. `@sideboard_after = #{E:@sideboard_module_task}`. The row contains
  `#{E:@sideboard_after}`. Changing module definitions takes effect
  on the next expansion. Reload after changing order.
  Unknown IDs render empty and appear as missing in `./sideboard.tmux doctor`.
- Each format returns a short inline fragment including its own conditional
  spacing. Empty means zero cells. Inherit style. No range, list, newline,
  unscoped style reset, recursive slot reference or shell job. Treat format definitions
  like trusted tmux configuration. Never apply E to external data. A provider
  owns its data, hooks and cleanup. Sideboard owns only composition and its
  bundled definitions. Document scope, maximum cells and refresh trigger
  for each module.
- A task provider might publish `@acme_task_state` on a pane. Its companion
  format can test the enum and emit a fixed symbol. For a single window
  result across many panes, the provider reduces on change and publishes
  a window option. No agent-specific code belongs in the composer.

### Verification

Use `bash tests/modules.sh` as an integration example. It exercises late
registration, removal, overrides, two clients and clicks. Test inline
fragments with no data, an inactive pane, a long window name and a narrow
sidebar. A mounted definition can be changed without reinstalling Sideboard.
Never modify the traditional status options from an extension.

## Drawer extensions

Each drawer view has a unique lowercase ID. The first listed view is the
default. After changing the list or height, reload Sideboard. Use a trusted
format with explicit native line breaks for the body.

```tmux
set -g @sideboard_drawer_module_workspace '  Session  #{q/h:session_name}#[nl]  Windows  #{session_windows}'
set -g @sideboard_drawer_modules 'pane workspace git preview'
```

Run `./sideboard.tmux drawer workspace` to open the example. Sideboard adds
the title in native control range 8 and optional arrows in ranges 7 and 9.
Budget one row for the title and one for the closing rule on framed views
at least five rows high. Custom authors must enforce this limit themselves. Avoid ranges, commands, recursive expansion
of data and unscoped styles. Use `q/h` for literal hash signs in data.
Reserved names include `pane`, `git`, `preview`, `toggle`, `next`, `previous`,
`reset`, `popup`, `menu`, `taller`, `shorter`, `click`, `cycle` and `choose`.
The menu assigns numeric shortcuts to the first nine configured views.

## Executable drawer providers

For computed content, register an executable using an absolute path.
Sideboard runs it directly without interpreting a shell command. Register
only trusted code. Simple `@sideboard_drawer_module_ID` formats above
remain supported.

```tmux
set -g @sideboard_provider_workspace '/absolute/path/to/workspace'
set -g @sideboard_drawer_modules 'git workspace tasks'
```

Make the following file executable, reload and run
`./sideboard.tmux drawer workspace` from the checkout.

```bash
#!/usr/bin/env bash
set -eu
case $1 in
  describe)
    echo 'WORKSPACE|◆|session|0'
    echo '#{session_windows}:#{session_attached}'
    ;;
  collect)
    tmux display -p -t "$2:" 'Windows  #{session_windows}'
    tmux display -p -t "$2:" 'Clients  #{session_attached}'
    ;;
esac
```

- **Registration** uses the same lowercase IDs as format drawers. The
  core IDs `pane`, `git` and `preview` are reserved. Explicit executable
  paths take precedence over format definitions, which in turn take
  precedence over bundled executables in `drawers/`.
- **`describe`** runs during setup. Print `TITLE|icon|scope|seconds`
  with an ASCII title (letters, digits, spaces, underscores or hyphens),
  a plain icon, scope `pane`, `session` or `server`, and 0–9999 seconds.
  A second line can contain a trusted native watch format evaluated in
  each visible session. Use short state identifiers and no shell jobs.
  Changes trigger collection independently of timed sampling.
  `@sideboard_ID_refresh_interval` overrides the interval on reload.
- **`collect SESSION_ID PANE_ID`** runs on explicit selection and when
  visible monitors fire. Use the supplied IDs, never an implicit current
  pane. Keep collection short and read-only. Print one plain line per
  row. A nonzero exit shows `Provider unavailable`. Avoid secrets and
  control characters. The core keeps up to nine rows of 128 characters,
  escapes hashes, applies the height budget and supplies the frame.
- **Targets** are optional. Prefix a line with a pane ID and a tab, for
  example `printf '%s\tBuild failed\n' "$3"`. Sideboard separates the
  target from display text. Jump actions validate the ID against the
  current session. Server-wide providers cannot supply targets.
- **Lifetime** follows the configured drawer list. Server snapshots are
  shared, session snapshots are independent, and pane snapshots are
  hidden when the selection changes. Give pane providers a watch or
  interval to follow pane changes. With neither, select the drawer again
  to update it. Reloading after removal or unloading clears owned output,
  targets and monitors. The registration and provider files stay yours.

See [Tasks](drawers/tasks) for a complete session provider and
[System](drawers/system) for a server-wide sampler.

## Lessons from status-line plugins

- [Catppuccin](https://github.com/catppuccin/tmux/blob/main/docs/reference/status-line.md)
  composes modules through expanded user options. Borrow this interface.
  Complete themed segments can change styles and consume too much width.
- [Prefix Highlight](https://github.com/tmux-plugins/tmux-prefix-highlight)
  and [Mode Indicator](https://github.com/MunifTanjim/tmux-mode-indicator)
  suggest a single client indicator. Split synchronized-input warnings
  out so an inactive window can still be identified.
- [Gitmux](https://github.com/arl/gitmux) uses pane paths for Git context.
  Adapt the information to a cached compact signal. Avoid invoking Git
  once per visible window on redraw.
- [tmux-battery](https://github.com/tmux-plugins/tmux-battery),
  [tmux-cpu](https://github.com/tmux-plugins/tmux-cpu) and
  [tmux-online-status](https://github.com/tmux-plugins/tmux-online-status)
  suggest optional footer summaries when a producer already supplies
  values. Keep sampling outside the core.
- [tmux-continuum](https://github.com/tmux-plugins/tmux-continuum)
  documents conflicts when another plugin overwrites status-right.
  Keep one owner of the sidebar template and never repurpose status-right.

A placeholder rewritten by a plugin in status-left or status-right does
not automatically work in side-status-format. Claim direct compatibility
only after testing a specific exported format in the correct row context.
