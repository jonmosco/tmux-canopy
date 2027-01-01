# tmux-canopy

**Canopy is a customizable overlay for tmux 3.9’s native side panel.**
Browse sessions, windows and panes, jump to a running task, or check Git
changes without leaving your workspace.

[tmux 3.9 introduced `side-status`](https://github.com/tmux/tmux/blob/399ad939ed3df61f0d58e525df3aa35027121ee6/CHANGES#L35-L36),
a vertical status line on the left or right of the terminal. tmux draws the
panel and handles layout and scrolling. Canopy adds interactive views,
badges and drawers through tmux’s own formats and key bindings. It needs
no dedicated pane, fzf or background daemon.

[Quick start](#quick-start) · [Upgrading from 0.x](#upgrading-from-canopy-0x) · [Themes](#themes-and-removal) · [Modules](MODULES.md)

![A failing shipping test is fixed in Neovim and staged with Git. Canopy shows the pane tree, test status and stacked Git and System drawers.](docs/canopy.gif)

Watch the native tmux panel switch to Canopy’s outline view. A failing
test flags the editor window. After the fix passes, the Git drawer tracks
the change from modified to staged while System stays visible.

## What Canopy adds

- **Navigate the tree.** [Browse with the keyboard](#native-views-and-keyboard-browsing)
  or [click a row](#mouse-navigation) to focus a pane, even in another window.
  Pin favorites, fold branches and [rename windows in the sidebar](#sidebar-prompts).
- **See what needs attention.** Add badges for failed tasks, activity and
  bells. Open a [drawer](#drawer) for Git changes, SSH connections, running
  tasks, AI agents, system stats or a preview of the active pane.
  [Pin multiple drawers](#show-agents-and-git-together) to see them together.
- **Make it yours.** Keep your theme or choose a [bundled palette](#themes-and-removal).
  Pin a [date and clock](#date-and-clock-at-the-bottom) below the tree or
  [write a module](MODULES.md) for your own workflow.

<details>
<summary>Try the demo from a local checkout</summary>

Inside tmux, start in the root of the checkout and open the native sidebar.

```sh
tmux set -g side-status left
```

Save the following as `canopy.conf` in the checkout. The recording uses
the bundled Dracula palette and a one-second Git refresh for immediate
feedback while editing.

```tmux
set -g side-status-width 35
set -g @canopy_palette dracula
set -g @canopy_views on
set -g @canopy_header_modules mode
set -g @canopy_after_modules 'splits git task'
set -g @canopy_drawer_controls on
set -g @canopy_drawer_modules 'git system pane'
set -g @canopy_drawer_pinned system
set -g @canopy_git_refresh_interval 1
set -g @canopy_drawer_text_color '#E2E0EE'
run-shell './examples/git.tmux'
run-shell './examples/task.tmux'
run-shell './tmux-canopy.tmux'
```

Run `tmux source-file canopy.conf`. Press **prefix + Alt-v** to switch
from the theme to the outline, then **prefix + Alt-d** to open Git and
System. Use **prefix + Alt-b**, then **f** to pin the selected window
and **Esc** to return to your pane.

The recording uses a sample Python project in a split window.
To get the same task badges in your project, run your test command
through the checkout’s `examples/task` helper, for example
`~/repos/tmux-canopy/examples/task python3 -m unittest -v`.

</details>

## Upgrading from Canopy 0.x

Canopy 1.0 moves from the previous dock to tmux’s native side panel.
The [legacy branch](https://github.com/jonmosco/tmux-canopy/tree/legacy)
preserves the dock, popup, CLI and agent integrations for older tmux builds.

The repository and `tmux-canopy.tmux` entry point stay the same. The
configuration and workflow change in 1.0.

- Enable `side-status left` or `side-status right` in your configuration.
  The old **prefix + T** dock binding is gone. To toggle a left sidebar, use
  `bind-key T if-shell -F '#{==:#{side-status},off}' 'set side-status left' 'set side-status off'`.
- Replace legacy `@tmux-canopy-*` settings with the [quick start](#quick-start)
  below. Native options use `@canopy_*`. Existing settings are not converted.
- If you installed agent hooks, keep their legacy checkout at the same path
  or remove them with the [legacy CLI](https://github.com/jonmosco/tmux-canopy/blob/legacy/docs/reference.md)
  before updating. The native Agents drawer can read existing reports.
  It does not install hooks or include the old `canopy` executable.
- Close the old dock and start a fresh tmux server for the new configuration
  when convenient. Reloading alone can leave old bindings and hooks active.

### Staying on the legacy branch

For a fresh TPM installation of the previous interface, use
`set -g @plugin 'jonmosco/tmux-canopy#legacy'` instead of the main plugin line.
For an existing checkout, also switch the branch from its directory before
updating. These commands assume the standard TPM path and a clean checkout.

```sh
cd ~/.tmux/plugins/tmux-canopy
git remote set-branches --add origin legacy
git fetch origin
git switch legacy
```

## Quick start

Requires Bash and a tmux build with `side-status` (tested on 3.9-rc).
Inside tmux, run `tmux show-options -gv side-status`. If it prints `off`,
`left` or `right`, your build supports the panel. If tmux reports an unknown
option, upgrade tmux or [stay on the legacy branch](#staying-on-the-legacy-branch).

Add these lines before TPM starts, reload your configuration and press
**prefix + I**. Load Canopy after any theme that sets `side-status-format`.

```tmux
set -g side-status left
set -g side-status-width 28
set -g @canopy_views on
set -g @canopy_before_modules 'sync manual'
set -g @canopy_after_modules 'splits'
set -g @canopy_header_modules 'mode'
set -g @canopy_session_modules 'clients'
set -g @plugin 'jonmosco/tmux-canopy'
```

Press **prefix + Alt-b** to browse, then **Enter** to select a target.

For a local checkout replace the plugin line with
`run-shell '~/repos/tmux-canopy/tmux-canopy.tmux'`. Reload after changing
the module lists. Each list accepts space-separated names in display order.
Set a list to `''` to disable it. Duplicate names in one list appear once.

| Module | Recommended slot | What appears |
| --- | --- | --- |
| `manual` | before | Each pane's badge in pane order |
| `sync` | before | `SYNC` when synchronize-panes is on |
| `splits` | after | `[N]` when the window has multiple panes |
| `activity`, `bell`, `silence` | before | `●`, `!`, `◌` for native window alerts |
| `zoom`, `marks`, `favorites` | before | `Z` for zoom, `◆` for the marked window, `★` for a pinned window |
| `directory` | after | Active pane's directory basename |
| `command` | after | Foreground program and elapsed seconds while OSC 133 reports a running command |
| `history` | after | Active pane's scrollback usage and limit |
| `layout` | after | Columns, rows, mixed splits or single-pane dimensions |
| `mode` | header | `PREFIX`, `COPY`, `MODE` or `NORMAL` for this client |
| `date`, `clock` | footer | Local date and time on the tmux server |
| `clients` | session | Attached count above one on native session headers |

The default tree shows session headers only with multiple sessions. Client
counts update on the next native redraw, which can lag after attachment.
The `mode` header shows `NORMAL` during ordinary input, `PREFIX` while
tmux waits for a key, `COPY` in copy mode and `MODE` in other pane modes.

### Date and clock at the bottom

To move the time into the sidebar, add these lines before Canopy loads.
Leave out `status off` to keep the horizontal bar too.

```tmux
set -g status off
set -g status-interval 5
set -g @canopy_footer_position bottom
set -g @canopy_footer_modules 'date clock'
set -g @canopy_date_format '%a %b %d'
set -g @canopy_clock_format '%H:%M'
```

The default footer position (`tree`) follows the last list row. With
`bottom`, Canopy centers the footer on the last available row, below
any open drawer. Both positions accept custom modules. Use `clock` alone
for a narrow sidebar.

The example shows the default date and clock formats. For a 12-hour clock
use `%I:%M %p`. tmux expands these formats on native redraws. The example
sets the global redraw interval to five seconds. For seconds, use
`%H:%M:%S` and set `status-interval` to `1`.

## Sidebar prompts

Source the optional bindings before loading Canopy to edit names and
confirm actions at the top of the native sidebar. Adjust the checkout path
for your installation.

```tmux
source-file ~/repos/tmux-canopy/conf/prompts.conf
```

This file sets `@canopy_prompts on` and replaces these prefix bindings.
The plugin leaves them alone unless you source the file.

| Prefix key | Action |
| --- | --- |
| `,` or `$` | Rename the current window or session |
| `'` or `.` | Select a window by index or move it to another index |
| `f` | Find a window |
| `x` or `&` | Confirm closing a pane or window with `y` |

Type printable ASCII characters to append to the current name. Backspace
deletes one character, Ctrl-u clears the field, Enter submits and Escape
or Ctrl-c cancels. **Avoid terminal paste** while editing. tmux can send
pasted text directly to the active pane, bypassing the prompt key table.
When the sidebar is hidden, text editing falls back to a pane prompt.

Custom mouse menus can use the same actions. For instance, this menu
entry targets the window under the mouse in a `display-menu -t=` binding.

```tmux
"Rename Window" r { run-shell '#{q:@canopy_executable} prompt window #{client_pid} #{q:client_tty} #{window_id}' }
```

To remove the bindings, remove the source line and restore your previous
prefix bindings or restart tmux. Set `@canopy_prompts off` and reload
Canopy to remove its editing tables from a running server.

## Mouse navigation

To make the whole row clickable, add these settings before Canopy loads.

```tmux
set -g mouse on
set -g @canopy_mouse on
set -g @canopy_views on
```

In Outline, left-click a window or a pane to focus it. Clicking a pane in
another window selects both in one step. You can click the label, the empty
space beside it or the right-hand badges. Session rows switch sessions.
The sidebar border and drawer controls keep their own actions.

Canopy extends tmux’s default `MouseDown1SideStatus` binding only when
`@canopy_mouse` is on. A custom binding takes precedence. Set the option
to `off` and reload to restore the default. Right-click bindings stay
unchanged. For menus that rely on native pane targets, select the window
first. Inactive windows’ pane rows use a custom range to enable the jump.

## Native views and keyboard browsing

To try the views, put the following before Canopy loads and reload tmux.
Your existing tree stays visible until you select a view.

```tmux
set -g @canopy_views on
```

Press **prefix + Alt-v** to cycle through the following views and back to
your theme. **Prefix + Alt-b** starts browsing the current view or opens
the outline from your theme.

| View | Rows |
| --- | --- |
| `outline` | Current session's windows with foldable pane rows for splits |
| `windows` | Current session's windows without children |
| `sessions` | All sessions with their window counts |
| `favorites` | Pinned sessions and pinned windows in this session |
| `alerts` | Windows in this session with bell, activity or silence flags |

| While browsing | Action |
| --- | --- |
| ↑ / ↓ or `k` / `j` | Move the highlight without changing focus |
| Enter / Esc | Select the highlighted target or leave browsing in the current view |
| Tab / `q` | Cycle views or return to the theme |
| Space | Fold or expand a split window in the outline |
| `f` | Pin or unpin the session or window. Pane rows pin their parent. |
| `m` / `M` | Toggle tmux's marked pane on a pane or window row, or jump to the mark |

Pinned entries sort first in the outline, windows and sessions views.
Views use native mouse ranges, the configured modules, header, footer and
drawer. With the slot-aware Dracula sidebar, all five views inherit
the toolbar, scroll markers, row colors and icons. The underline follows
the browsing cursor while the active window keeps its highlight. Other
custom layouts use the portable view renderer. Press `q` while browsing to
restore the full original tree.

Clients in the same session share the active view and highlight.
Pins and folds follow the tmux window
or session until toggled or destroyed. Existing bindings take precedence.

From the checkout inside tmux, use `./tmux-canopy.tmux view alerts` to open
a view directly or `./tmux-canopy.tmux view theme` to return. Set
`@canopy_views` to `off` and reload to remove the view bindings.

Canopy leaves monitoring settings alone. Enable only the events you
want, for example with `setw -g monitor-activity on`, `setw -g monitor-bell on`
or `setw -g monitor-silence 60`. Skip alert and mark badges if your theme
already shows them. The command timer requires shell integration that
emits OSC 133 and updates on native redraws.

## Drawer

Open a bottom drawer without leaving the active pane. It starts hidden.
For a local checkout, put these settings before the Canopy plugin line
and reload tmux. Adjust the path for a TPM installation.

```tmux
set -g @canopy_drawer 'on'
set -g @canopy_drawer_modules 'pane git preview'
set -g @canopy_drawer_height 7
set -g @canopy_drawer_controls 'on'
set -g @canopy_git_auto 'on'
run-shell '~/repos/tmux-canopy/examples/git.tmux'
```

With controls enabled and tmux mouse mode on, the Git view looks like this.

```text
╭─ ⑂ GIT                    ‹  ›
│  Branch    main
│  Modified  3
│  Staged    1
│  Untracked 2
│  Remote    ↑2 ↓0
╰───────────────────────────────
```

| Action | Mouse or keyboard | Shell command from the checkout |
| --- | --- | --- |
| Toggle | Prefix + Alt-d | `./tmux-canopy.tmux drawer toggle` |
| Next view | Title, › or prefix + Alt-i | `./tmux-canopy.tmux drawer next` |
| Previous view | ‹ | `./tmux-canopy.tmux drawer previous` |
| View and size menu | Right-click title or prefix + Alt-m | `./tmux-canopy.tmux drawer menu` |
| Expand terminal snapshot | Double-click title, then q to close | `./tmux-canopy.tmux drawer popup` |
| Adjust height | + or - in the menu | `./tmux-canopy.tmux drawer taller` or `shorter` |

Bindings are opt-in. Existing assignments win. The title waits briefly
for a second click before cycling. The popup requires `less`. Use
`./tmux-canopy.tmux drawer pane`, `git` or `preview` to select a view directly.
Each session remembers its selection, visibility and height until
`./tmux-canopy.tmux drawer reset` restores the configured defaults.

### Show Agents and Git together

Put these options before the Canopy plugin line and reload tmux. Adjust
the Git helper path to your checkout. In an existing session, run
`./tmux-canopy.tmux drawer agents` to open Agents above Git.

```tmux
set -g @canopy_drawer on
set -g @canopy_drawer_modules 'agents git pane'
set -g @canopy_drawer_pinned 'git'
set -g @canopy_drawer_height 5
set -g @canopy_git_refresh_interval 10
run-shell '~/repos/tmux-canopy/examples/git.tmux'
```

The first module is the default top drawer. Pin any number of modules
from the list below it, in display order. For example, pin `'agents git'`
to keep both visible when you switch to Pane. Each drawer appears once,
even if you select a pinned drawer. Title controls and row jumps apply
to the top drawer. Toggle opens or closes all drawers together.

Each drawer gets the same height budget. Two five-row drawers need a
terminal at least 16 rows tall. Shorter clients hide the lowest drawers
first. Timed updates pause for drawers no client can see. To return to a
single drawer, set `@canopy_drawer_pinned` to `''` and reload Canopy.

### Additional drawers

Add any of these providers to the list **before** loading Canopy, then
reload tmux. The default list remains `pane git preview`.

```tmux
set -g @canopy_drawer_modules 'pane git tasks ssh agents system preview'
set -g @canopy_drawer_controls on
```

Open a drawer from the checkout with `./tmux-canopy.tmux drawer tasks` or
press **prefix + Alt-m** to choose one. In Tasks, SSH and Agents the first
number pair is the window and pane index. Use the menu's **Jump to row**
actions or `./tmux-canopy.tmux jump 1` to visit the first result.

| ID | What it shows | Default timed refresh |
| --- | --- | --- |
| `tasks` | Latest tracked command in each pane, failures first, then running and successful commands | 5s |
| `ssh` | Outbound SSH sessions, with optional destination, environment and age | 30s |
| `agents` | Agents needing input first, then other reported agents and recognized foreground programs | 15s |
| `system` | CPU, memory, root disk use, load and uptime on the tmux server | 5s |

Tasks, SSH and Agents also follow changes through native tmux monitors.
Set `@canopy_tasks_scope`, `@canopy_ssh_scope` or
`@canopy_agents_scope` to `pane` to limit that drawer to the active
pane. Each defaults to the current session. Use
`@canopy_<id>_refresh_interval` to adjust timing. Zero disables periodic
samples while retaining event updates. Explicitly opening a drawer collects
a fresh snapshot even with periodic sampling off.

**Tasks** uses OSC 133 events when available. Run `./examples/task make test`
to track a command explicitly. The wrapper records the executable name,
timing and exit code. Arguments stay private. Finished OSC-only commands
are labeled `command`. Set `@canopy_tasks_min_duration` in seconds to
hide short commands. Each pane contributes at most one result.

**SSH** recognizes a foreground `ssh` process but cannot infer its host.
Use `./examples/ssh -p 2222 me@prod-web` in place of `ssh` to display
the supplied destination. The wrapper accepts an optional port before
the destination and forwards the remaining arguments to SSH. It does
not resolve aliases or inspect jump hosts. Optional hostname globs such
as `set -g @canopy_ssh_production 'prod-*'` and
`set -g @canopy_ssh_staging 'stage-*'` add text labels.

**Agents** requires Python 3. It recognizes foreground commands such as
`claude`, `codex`, `gemini`, `opencode` and `cursor-agent` as `open`.
For lifecycle details it reads existing legacy Canopy pane reports. `WAIT` means
a parent or child needs input, and `+N` counts active children. Reports
need a matching pane and live process identity and expire after 24 hours.
The drawer installs no agent hooks and reads no prompts or replies.

**System** uses local macOS or Linux tools. macOS RAM estimates active,
wired and compressed memory. Linux uses total minus available memory.
SSH connections do not change which machine is sampled.

Clients sharing a session can see its drawer data, including SSH labels.
Snapshots live in tmux options until refreshed, removed on reload or
unloaded. See [the provider API](MODULES.md#executable-drawer-providers)
to add your own drawer without changing Canopy.

### Appearance

The first configured module is the initial view. Drawer accents follow the
bundled palette or inherit from the row. To override the accent, set `@canopy_drawer_color` to
`'#AA99FF'`. To give the body text a separate color, set
`@canopy_drawer_text_color` to a tmux color such as `'#E2E0EE'`.
Otherwise it uses the sidebar foreground. Set `@canopy_drawer_icons` or `@canopy_drawer_border` to
`off` for a simpler header. Height is a maximum of 3–10 rows, including
the title. A closing rule appears on framed views of five rows or more.
Short clients hide the drawer to leave six rows for the tree and headers.

Bottom placement counts native `#[nl]` breaks in the expanded format per
client. Set `@canopy_drawer_position` to `tree` to follow the last row
instead, especially for custom layouts with other kinds of line breaks.
See [drawer extensions](MODULES.md#drawer-extensions) to add a view.

### Refresh visible drawers

Add these optional settings **before** loading Canopy, then reload it.
Both default to `0`, which disables timed updates for that view.

```tmux
set -g @canopy_git_refresh_interval 5
set -g @canopy_preview_refresh_interval 2
```

Use whole seconds from 1 to 9999. Native tmux format monitors check
visibility once a second. While a view is visible, updates follow the
configured time boundaries, so the first update can come sooner. The
sidebar must be enabled, the drawer open and at least one attached
terminal tall enough to show it. Multiple clients sharing a session
share its snapshot. Canopy leaves `status-interval` alone.

The Git interval needs the bundled `examples/git.tmux` provider. It picks up
background file changes even when no shell command finishes. The separate
`@canopy_git_auto` event hooks still update Git badges across the server.

**Preview privacy** — With timed Preview enabled, switching panes while
Preview is visible automatically captures the newly active pane on the
next refresh. Leave the interval at zero for manual snapshots only.

### Data and privacy

- **Pane** follows the active pane and shows its command, folder and size.
- **Git** refreshes on opening the view with the bundled provider loaded.
  Modified counts unstaged tracked changes. Staged and modified can both
  include the same file. Arrows count commits ahead of and behind the local
  upstream reference. No fetch runs. Optional `@canopy_git_auto` refreshes
  on window and pane changes and on command completion for shells that emit
  OSC 133. Other shells can run `examples/git-refresh` manually. External
  file changes appear on the next refresh. Automatic hooks apply server-wide.
- **Preview** captures recent visible terminal rows on selection, including
  cycling. Pinning Preview also captures the pane when opening or switching
  drawers while Preview fits. Clients in the same session can see the text. The rows stay in
  tmux session options until closing, switching views, resetting or unloading.
  Switching panes hides the previous snapshot. With the default interval,
  select preview again to refresh it. Omit `preview` from the list to avoid capture while cycling.

## Diagnostics and narrow layouts

Run `./tmux-canopy.tmux doctor` inside tmux to inspect the installation, current
session width, available modules and configured lists without changing them.
A missing module stays blank until its plugin registers a definition.
Reload after editing lists. The report describes configuration, so a module
can be listed even when the theme omits its slot.

Choose which modules get priority on a narrow sidebar. These optional
lists take effect **below** the configured width (default 20). Unspecified
lists keep their normal layout. An empty compact list hides that slot.

```tmux
set -g @canopy_compact_width 20
set -g @canopy_compact_before_modules 'sync manual'
set -g @canopy_compact_after_modules 'task'
```

## Try a badge

Run these commands in a tmux pane, one at a time.

```sh
tmux set -p @canopy_badge '◆'
tmux set -pu @canopy_badge
```

Use short, trusted symbols. Never pass prompts or raw tool output as badges.

## Add an external module

This module shows a pane count even for single-pane windows. Put its
definition in tmux.conf or in a separate TPM plugin.

```tmux
set -g @canopy_module_mycount ' (#{window_panes})'
set -g @canopy_after_modules 'mycount'
```

See [the module guide](MODULES.md) for the interface. To try the two
standalone examples from a local checkout, use these settings instead.

```tmux
set -g @canopy_after_modules 'splits git task'
run-shell '~/repos/tmux-canopy/examples/git.tmux'
run-shell '~/repos/tmux-canopy/examples/task.tmux'
```

From a pane in a Git repository, run the following as needed.

```sh
~/repos/tmux-canopy/examples/git-refresh
~/repos/tmux-canopy/examples/task make test
```

- Git shows `GIT` or `GIT*` for the active pane's last clean or dirty
  snapshot. Run the refresh command after changes. The signal hides on
  directory mismatch. No Git command runs during redraw.
- Task shows `RUN` during a wrapped command, `FAIL` on failure and nothing
  on success. Failure in any split takes priority. The wrapper returns the
  command's exit code. Run another task or clear a stranded signal with
  `tmux set -pu @task_state`.

## Themes and removal

Canopy keeps your existing tmux theme by default (`inherit`). To color
just the sidebar, add one setting before Canopy or TPM starts, then
reload your tmux configuration.

```tmux
set -g @canopy_palette 'catppuccin-mocha'
```

| Palette | Background | Active row accent |
| --- | --- | --- |
| `catppuccin-mocha` | Base | Mauve |
| `dracula` | Charcoal | Purple |
| `tokyo-night` | Midnight blue | Blue |
| `nord` | Polar Night | Frost |

All four use the same native session and window tree, style all five
views and supply a drawer accent. An explicit `@canopy_drawer_color`
wins. The horizontal status line stays unchanged. For the closest colors,
use a terminal configured for true color.

To preview a palette inside tmux, run these commands from the checkout.
Use `inherit` in place of `nord` to return to your saved layout and colors.

```sh
tmux set -g @canopy_palette nord
./tmux-canopy.tmux
```

### Custom layouts

With `inherit`, Canopy decorates every literal `#I:#W` in the global format. For custom
layouts use `#{@canopy_slot}` and `#{@canopy_after_slot}` around the
window label inside its range. Use `#{@canopy_session_slot}` in a session
row. Any explicit marker disables automatic insertion for the whole template.
Templates without markers or the literal label and session-local overrides
are left alone.

If a different theme replaces the installed format, run
`./tmux-canopy.tmux reinstall` from the checkout to adopt it. To remove Canopy,
run `./tmux-canopy.tmux unload` inside tmux before removing the plugin line.
It restores the saved template only if the installed format still matches.
Remove example definitions separately with `./examples/task.tmux unload`
and `./examples/git.tmux unload`. Configuration and pane data stay yours.

## Development

Use a side-status capable tmux on PATH and a UTF-8 locale. The tests use
disposable servers. The module suite needs Git.

```sh
shellcheck -x tmux-canopy.tmux tests/*.sh examples/* drawers/{agents,ssh,system,tasks}
bash tests/smoke.sh
bash tests/modules.sh
bash tests/scale.sh
bash tests/drawer.sh
bash tests/git.sh
bash tests/refresh.sh
bash tests/views.sh
bash tests/view-theme.sh
bash tests/prompts.sh
bash tests/providers.sh
```

Set `TPM_DIR` to the absolute path of a local TPM checkout for the scale
test to load Canopy through TPM. CI builds upstream tmux at `226c9643`
(next-3.9). The scale test scrolls a right sidebar across 101 windows.
For a fresh grid capture, run `CANOPY_CAPTURE=/tmp/sidebar.txt bash tests/modules.sh`.
See [architecture](ARCHITECTURE.md) and [roadmap](ROADMAP.md) for the
agent integration roadmap.

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
