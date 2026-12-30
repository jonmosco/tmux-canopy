# Configuration and command reference

Start with the [installation instructions](../README.md#quick-start) or [watch the demos](../README.md#preview).

<a id="current-features"></a>

## Find a topic

| I want to... | See |
|---|---|
| Navigate the sidebar | [Shortcuts](#first-steps), [mouse](#mouse), [views](#views), [preview](#preview) |
| Find a pane or return to a session | [Quick switcher and history](#global-quick-switcher), [Tree filters](#tree-filters) |
| Organize my workspace | [Action menus](#native-object-actions), [moving panes and windows](#moving-windows-and-panes), [layouts](#content-layouts) |
| Change the dock or use a popup | [Configuration](#configuration), [display modes](#display-modes), [compact windows](#compact-single-pane-windows) |
| Customize labels and colors | [Appearance](#appearance), [icons](#icons), [Git branches](#git-branch-context), [directory refresh](#directory-change-refresh) |
| Monitor coding agents | [Setup](#agent-lifecycle-adapters), [status and requests](#reading-agent-status), [filters](#agent-filters), [task names](#agent-task-names) |
| Get notified | [Sidebar badges](#notifications), [desktop and tmux alerts](#alerts) |
| Troubleshoot | [Launch problems](#failure-diagnostics-and-launch-behavior), [missing reports](#missing-agent-reports), [limitations](#limitations) |
| Contribute | [Architecture](#architecture), [refresh costs](#measured-refresh-costs), [development](#development) |

## Requirements

- tmux with the required popup/menu, literal command prompts, full-height split, environment, `run-shell -C`, and numeric-format capabilities (tested with 3.7c and 3.8, both in CI; checked before opening)
- Bash 4.4 or newer and `awk`
- fzf with NUL/multiline input, stable IDs, whole-item highlighting and the required actions (tested with 0.74.4; the actual UI options are checked before opening)
- A procps-compatible `ps` for the Processes view
- `less` for the optional enlarged preview popup
- Python 3 for the `canopy` CLI, lifecycle adapters, and optional working-state animation. The basic sidebar runs without it.

## Usage

Press `prefix + T` (`Ctrl-b`, then `Shift-t` by default) from any pane to open or close Canopy.
Use `prefix + Alt-t` to switch focus between the dock and your previous content pane.
It opens Canopy if closed and dismisses an open popup.

To change the focus shortcut, set `@tmux-canopy-focus-key` (default `M-t`, or `off` to disable) and reload the plugin. If both shortcuts use the same key, the toggle takes precedence.

### First steps

The highlight follows the row you're browsing. The green marker stays on your active pane until you focus another one; while the highlight is still on the live row, switching panes, windows, or sessions carries it along. Use `/` to search visible rows, or `Ctrl-g` to include folded branches and other sessions.

| Key | Action |
|---|---|
| `1` / `2` / `3` | Switch to Tree, Processes, or Buffers view |
| `4` | Agents view: only panes with an agent (agent mode on; with it off, a message points to `A`) |
| `Tab` | Toggle between Tree and Agents view (or return to Tree from Processes or Buffers) |
| `j` / `k` or arrows | Move selection |
| `h` / Left | Collapse the selected node or pane's window |
| `l` / Right | Expand the selected session or window |
| `H` / Shift-h | Collapse all sessions and windows in Tree or Agents view |
| `L` / Shift-l | Expand all sessions and windows in Tree or Agents view |
| `Enter` | Focus a tree/process target, paste a buffer, or complete move/link placement |
| `a` | Open the selected object's native action menu |
| `z` | Toggle zoom on the selected pane or window |
| `b` | Break the selected pane into its own window |
| `A` | Turn agent mode on or off for this client; Tree stays on `1` |
| `n` | Jump to the longest-waiting or interrupted agent, then fall back to unread completions |
| `i` | Cycle the drawer between Terminal preview, Agent inspector, and Agent list; show it if hidden |
| `f` | Show or hide the footer |
| `p` | Toggle the preview drawer on/off without closing the sidebar |
| `Shift-p` | Open an enlarged read-only preview popup (`q` closes; arrows scroll) |
| `prefix + Space` | Cycle content layouts while leaving the sidebar fixed |
| `m` | Mark the selected window or pane as the move source; press again to cancel |
| `c` | Cancel move mode |
| `r` | Rename the selected session or window, or name a verified agent task on a pane row |
| `>` | Type a line into the selected pane (a window row sends to its active content pane) from a tmux prompt, followed by Enter; focus stays where it is |
| `x`, `x` | Arm and confirm deletion of the selected pane, window, session, or paste buffer within five seconds |
| `u` | Clear notifications for the selected pane/window/session |
| `U` | Clear all sidebar notifications |
| `[` / `]` | Select the previous or next width preset |
| `w` | Cycle width presets |
| `s` | Create a horizontal split from the selected node |
| `v` | Create a vertical split from the selected node |
| `t` | Create a window in the selected node's session |
| `S` | Create a session named for the git repository, or the next `session-N` |
| `N` | Create a named session with a prompt |
| `/` | Enter fuzzy-filter mode |
| `F` / `Ctrl-f` | Open filters for Tree or Agents; Ctrl-f also works while searching |
| `Ctrl-g` | Open the global quick switcher, including collapsed panes |
| `Ctrl-o` | Return the selection pointer to the current pane or its visible parent |
| `Esc` | Leave fuzzy search (keeping Tree and Agent filters), cancel a pending move/link/delete, or return focus to the content pane from a dock |
| `Ctrl-r` | Refresh |
| `Ctrl-h` / `Ctrl-l` | Focus the pane to the left / right from a dock; Ctrl-h remains Backspace while searching |
| `Ctrl-j` / `Ctrl-k` | Move selection down / up |
| `?` | Open scrollable Help, starting with actions for the current view and selection; the wheel, `j`/`k`, or arrows scroll, Space pages, `q`/Esc closes |
| `g` | Open the scrollable legend of tree symbols, colors, badges, and labels |
| `Ctrl-q` | Close |
| `q` / `Esc` | Close popup (in popup mode) |
| `prefix + T` | Toggle the sidebar or popup open or closed |
| `prefix + Alt-t` | Focus the sidebar or return to the previous content pane; open if closed |
| `prefix + Alt-s` | Switch to this client's previous live session, even with the sidebar closed |

Tree navigation starts in a normal mode so navigation and creation keys remain available. Press `/` before typing a fuzzy query; normal-mode letter bindings are temporarily disabled while filtering. Expanded state lasts for the lifetime of each sidebar process; in popup mode, the view, footer setting, Tree and Agent filters, and folds are cached per client and restored when you reopen the popup.

When vim-tmux-navigator forwards Ctrl-h/j/k/l into fzf, Canopy handles these
keys without changing the navigator's root bindings. Use Ctrl-l to leave a left
dock, Ctrl-h to leave a right dock, and normal tmux navigation to return.

`A` enables agent detection for this client. For verified working and waiting states, [install an adapter](#agent-lifecycle-adapters).

`H` collapses every branch, leaving only session rows; `L` opens every branch again. These commands affect the whole tree, including linked windows, and leave move/link/delete state intact. They do nothing in Processes or Buffers view. While searching, uppercase `H` and `L` are ordinary search text.

Creation is relative to the selected object. Selecting a session or window resolves its active non-sidebar pane; selecting a pane uses that pane directly. Splits and new windows inherit that pane's working directory. Creation focuses the new object while leaving the sidebar visible; use your pane-navigation binding (such as `prefix + Left` or `prefix + Right`) to return to it.

Help opens in an overlay sized for your terminal, with highlighted command keys and wrapped descriptions. Narrow views stack each key above its description; wider views align them side by side. Use the mouse wheel to scroll three lines at a time, `b` to page back, and `g`/`G` for the beginning/end. The same wheel controls work in the Legend. Clicks do not activate help entries; press `q` or Esc to close. The sidebar keeps its current view behind the overlay, and all pane sizes stay unchanged. Running `scripts/help --render` directly also supports Help in the current terminal.

Press `g` in the sidebar to open the same responsive overlay as a legend. It explains the selection pointer, active-location dot, unread badges, tree guides, pane command/title/directory, and filter markers. An amber dot means unread terminal output, not that an agent needs input. Run `scripts/help --legend --print 80` to read the legend outside tmux.

### Mouse

With tmux's `mouse` option on, a click selects a row (on either line of a two-line pane row) and a double-click focuses its target. Clicking a row from another pane focuses the sidebar and keeps the clicked row selected; entering the sidebar from the keyboard selects the active pane's row instead. The wheel scrolls the tree without moving the selection, which follows only when it reaches the edge of the view; when the whole tree fits, the wheel moves the selection instead. Dragging the sidebar's border resizes it. In Help and Legend overlays, the wheel scrolls their text rather than the tree; clicks do not activate commands. Set `set -g mouse on` in your tmux configuration so every session has the mouse; `set mouse on` typed in one session applies to that session only.

### Tree filters

Press **F** (or **Ctrl-f**, including while searching) to choose:

- **All sessions** - the complete tree, subject to any text rules.
- **Current session** - the owning client's current session; follows session changes.
- **Unread** - panes with activity, bell, or silence notifications, plus their parents.
  Window-only alerts remain visible if the reporting pane has gone away. Focusing
  a window clears its terminal notifications, so it can disappear from this view.
  These notifications do not establish whether an agent needs input.
- **SSH sessions** - live `ssh`, `slogin`, `autossh`, and `mosh-client` panes and their parent windows/sessions.
- **Window contains / Pane title contains** - optional, case-insensitive literal
  substrings. Both rules combine with the selected view; an empty response clears
  that rule. Punctuation is literal, with no glob or regular-expression syntax.
  Native prompt keys follow tmux settings; Ctrl-c cancels.
- **Clear all filters** - show everything, including clearing both text rules.
- **Use configured defaults** - discard temporary overrides and read the options below.

The Tree header shows **All**, **Session**, **Unread**, or **SSH**. **+W** and **+T** indicate
active window-name and pane-title rules; open the filter menu to inspect or edit
those values. Very narrow sidebars abbreviate Session/Unread to S/U. No matches shows
an explicit hint to reopen the filter menu. Counts show matching/total objects.

Outside Agents view, selecting a filter returns to Tree view. Filters survive window changes and view
switches for the lifetime of that sidebar; Processes and Buffers remain independent.
`/` searches the rendered filtered tree, and **j/k/arrows** traverse those results.
**Enter** on a session/window focuses a matching descendant, including inside a
collapsed branch. Tree folds and search queries are preserved; selection stays on
its object while that object remains visible. Actions on a window still affect
that whole window, including content excluded by a filter.

**Ctrl-g** always searches all sessions/windows/panes. Native tmux next/previous
window bindings also retain their normal scope. Filters do not turn a multi-pane
window into a compact single-pane row merely because only one pane matches.

Optional startup/configuration defaults:

```tmux
set -g @tmux-canopy-filter 'all' # all, session, unread, ssh
set -g @tmux-canopy-filter-window '' # e.g. Orchestrator
set -g @tmux-canopy-filter-title '' # e.g. orch:
```

Reload configuration and press Ctrl-r to read changed defaults. A menu choice
keeps precedence until **Use configured defaults** or the sidebar is reopened.

### Agent cards

The default Agents layout (`tree`) follows your tree appearance. To switch just Agents to cards, add these settings to your tmux configuration:

```tmux
set -g @tmux-canopy-agent-layout 'cards'
# Optional branch and tracked line counts
set -g @tmux-canopy-git-context 'branch'
```

After loading the settings, enable agent monitoring with `A` if needed and press `4`. Use `Ctrl-r` to refresh an open view. Session headings show the number of matching panes. Expanded windows give way to cards in tmux order. Each card, including its request and subagents, is one selectable pane. Press `j` or `k` to move, `Enter` to focus, `>` to reply, or `i` to inspect. Press `h` on a card to fold its window and `l` on the folded window to reopen it.

The stripe and symbol show the agent state. The right edge shows elapsed time since the last verified state change, calculated on refresh. Stale and process-only entries have no timer. A task name takes precedence over the window name. A pending request is shown even when space is tight.

At 30 columns or wider, the last detail line shows the tmux window and pane indexes, project or directory, and optional Git branch. Compact density skips this line. With Git context enabled, Canopy runs one read-only `git diff --numstat HEAD` per distinct worktree with hook reports per card refresh. The `+added -deleted` totals cover tracked changes against HEAD across that worktree, including staged edits. They exclude untracked files and cannot attribute changes to a particular agent. Clean worktrees omit the counts.

### Agent filters

In Agents view (`4`), **F / Ctrl-f** opens a separate menu:

- **All agents** includes detected processes with unknown or stale state.
- **Needs input** includes verified waiting agents or parents with a waiting subagent.
- **Working** includes verified working agents or parents with working subagents,
  excluding agents needing input or interrupted.
- **Completed and unread** includes ready/ended agents with unread pane notifications,
  excluding parents with active subagents. With notifications disabled, this filter
  has no results. Focusing a pane clears its notifications and can remove it.
- **Interrupted** includes verified interrupted agents, unless a subagent needs input.
- **Repository contains** matches a case-insensitive literal substring of the pane's
  Git root path, including its folder name. Nested directories match their root;
  worktrees use their own root paths. Panes outside Git repositories do not match.
  Empty text clears the rule. This works with Git branch labels off and runs no Git commands.
- **Clear agent filters** resets both agent rules without changing Tree filters.

Status and repository rules combine with `/` search and preserve folds. The header
names the status and marks a repository rule with **+R**; open **F** to inspect its
value. Empty results show a hint to reopen the menu. Agent filters persist across
view/window switches for the sidebar's lifetime and are cached per client across popup invocations. The global **n** jump and **Ctrl-g**
quick switcher ignore them. Filtering does not change the workspace tree's order.

### Global quick switcher

Press **Ctrl-g** from any sidebar view, including while filtering. Type to search
all sessions, windows, and content panes in the current tmux server. Each result
includes its session/window context. Pane results also match command, title,
full working directory, and both [agent task names](#agent-task-names) (alias
and reported title). Linked windows have a result in each session.

With an empty query, up to five other sessions you visited appear first: **Previous**
followed by **Recent** in most-recent-first order. Each session appears once.
Window and pane results keep their normal order, as does the sidebar tree.
**Prefix + Alt-s** switches directly to **Previous**; repeat to switch back.
If you already bound `M-s`, Canopy leaves it alone by default. Set
`@tmux-canopy-last-session-key` to a different prefix key or `off` and reload
the plugin to change or disable the shortcut.

History is per attached terminal and includes native tmux session switches.
Sessions are tracked by ID, so renames preserve history and reusing a name
doesn't restore an old visit. Detaching clears that terminal's history.
When you confirm deletion of your current session in Canopy, it first switches
to the most recently visited surviving session, falling back to the first
available content pane if there is no history. The final session is protected.

**Enter** focuses the result; **Esc** or **Ctrl-q** cancels. This popup takes a fresh
snapshot when opened and has a read-only preview. It preserves the sidebar's
view, query, selection, and folds. Switching is navigation only, even with a
pending move or link; that operation stays pending. Removed targets are ignored.

### Compact single-pane windows

In the default `quiet` appearance, single-pane windows are combined into one row by default; set `@tmux-canopy-compact-single-panes` to `off` and press **Ctrl-r** to keep separate pane rows. In `folders` and `classic` appearances, the default is `off`; set `@tmux-canopy-compact-single-panes` to `on` (or use the `minimal` density, which enables it automatically) and press **Ctrl-r**. A window containing exactly one content pane becomes one line with its window name, application icon, command, and notification badge. The directory appears when the sidebar is wide enough.
Sidebar and slot panes do not count; filtering does not change pane counts.

The combined row keeps its window identity: **Enter** focuses the sole content
pane, **r** renames the window, and **a** opens window actions. Multi-pane windows
retain the normal hierarchy. The setting works with every density and preserves
saved folds, which apply again when compact mode is disabled or a second content
pane is added. Use the quick switcher to preview or focus any pane individually.

### Native object actions

Press `a` for a context-sensitive `tmux display-menu`.

- **Session:** new window, rename, information, and guarded deletion.
- **Window:** focus, rename, reorder, move/link marking, unlink, layouts, rotate panes, guarded synchronized input, information, and deletion.
- **Pane:** focus, zoom, swap, move, break into a window, dead-pane respawn, information, and deletion.

Linked window occurrences carry both stable window and session IDs internally, so unlink removes only the selected session occurrence. Linked, synchronized, and zoomed windows display `[linked:N]`, `[SYNC]`, and `[Z]` badges, and zoomed content panes display `[Z]`. Enabling synchronized input requires confirmation; disabling it is immediate. Respawn is limited to panes tmux reports as dead.

### Views

The same long-running fzf process switches among three built-in sources, plus Agents when enabled:

1. **Tree** - sessions, windows, panes, creation, movement, and native object actions.
2. **Processes** - one `ps` snapshot attributed beneath each live tmux pane PID. `Enter` focuses the owning pane; `a` offers validated `TERM` and confirmed `KILL` actions.
3. **Buffers** - native tmux paste buffers with previews. `Enter` pastes into the sidebar's current content target; `a` can paste, yank to the system clipboard, or arm deletion; `x`, `x` deletes the selected buffer.
4. **Agents (opt-in)** - only sessions, windows, and panes containing a live Codex, Claude Code, OpenCode, Gemini CLI, Antigravity (agy), Pi, Oh My Pi, Cursor Agent (`agent` → `cursor-agent`), GitHub Copilot CLI (`copilot`), Grok Build (`grok`), Crush, or Hermes Agent process. The header summarizes unique agent panes by reported state: `◆` needs input, `✕` interrupted, `▷` working, `✓` ready/ended, and `○` detected without a verified current state (including stale reports). An active subagent can raise its parent's priority but is not counted as another pane. Linked window occurrences are counted once. When space is tight, the header shows the leading state and total (such as `◆2/5`). ASCII uses `!`, `x`, `+`, `d`, and `o` instead. Parent rows count detected agent panes. Tree folds and native object actions still work, and `i` opens the selected pane's Agent inspector. Tree filters do not narrow this view; **F / Ctrl-f** opens its own status and repository filters (see [Agent filters](#agent-filters)), and `/` searches the visible agents. A process being present does not establish whether an agent is working or needs input. An agent counts for a pane only when it runs directly in that pane or under shells, runtimes, and sandbox wrappers (`bash`, `zsh`, `env`, `node`, `python`, `npx`, `uv`, `bwrap`, `firejail`, `sandbox-exec`, `nono`, `fence`, and similar); one started by another foreground program, such as an editor plugin inside Neovim, belongs to that program, so the pane is not an agent pane. Ctrl-r refreshes the process inventory.

The footer is a responsive action rail for the open view. Tree starts with
`↵ focus  a actions  ^q close  ? help  / search`; Agents with
`F filters  ↵ focus  n waiting  > reply  i inspector`; Processes with
`↵ focus  a actions  p preview  / search  ? help  ^q close`; and Buffers with
`↵ paste  a actions  x delete  / search  ? help  ^q close`. Lower-priority actions disappear
from the right as the sidebar narrows. ASCII mode spells `Enter` instead of
using `↵`. A waiting or interrupted agent or pending move, link, or delete temporarily
replaces the normal rail with the action needed to continue or cancel. Search
continues to show `Esc clear  Enter focus`. Press `f` to hide or restore the
footer in any view.

Process signals are revalidated immediately before delivery by walking the current parent chain back to the owning `#{pane_pid}`. Stale or reused PIDs are ignored.

Yanking a buffer pipes its bytes to the system clipboard through the first available tool: `pbcopy` (macOS; wrapped in `reattach-to-user-namespace` if present), `clip.exe` (WSL), `wl-copy` (Wayland), `xsel`/`xclip` (X11), or `putclip` (Cygwin). Set `@tmux-canopy-copy-command` to override the detected command entirely. If no tool is found, the sidebar reports it rather than failing silently.

### Moving windows and panes

Press `m` on a window or pane. The source remains visible with a `⇢` marker while you navigate the same stateful hierarchy.

- For a window, select any node in the destination session and press `Enter`. The window is moved to the next free index in that session.
- For a pane, select a destination pane or window and press `Enter`. A native tmux menu chooses left, right, above, below, or break into a new window.
- Press `m` on the marked source or `c` anywhere to cancel.

Ordinary `Enter` or double-click navigation does not synchronously reload the list inside the window transition. After focus settles, an owner-only background refresh updates the active markers. Native tmux keyboard, mouse, window creation, **pane splits**, and session changes use the same family of refresh paths; `after-split-window` forces a tree reload so a new pane appears immediately rather than only after the next focus change. Structural move operations still reload after completion.

The green `●` identifies the current content pane and its window/session occurrence; the highlighted row/pointer identifies the object you are browsing. While the pointer still marks the previous live content row, switching panes, windows, or sessions moves it with the green marker, however the switch was made (including native `select-window`, `select-pane`, and `choose-tree` bindings). Once you browse another row, the green marker moves alone and does not move the browse pointer or rewrite the Agent inspector: the drawer follows the selected sidebar row until you choose another row. Leaving the sidebar for a content pane, returning focus to the sidebar, or pressing `Ctrl-o` jumps the pointer to the current content pane, or its nearest visible window/session row when folded, and resumes following. That clears an active search query but leaves folds and tree filters intact. If filters hide the location entirely, it rings the bell. A collapsed active window/session retains its green marker. Entering the sidebar retains the last content pane (using native `pane_last` or the remembered target), instead of marking the sidebar as the working pane.

A pane switch inside the published window repaints immediately, moving the pointer if it was following the live row. A short-lived worker uses a 75 ms wait to catch later focus changes; window/session transitions and the first published location stay with that worker and decide whether the pointer follows by comparing the selection with the live row identity from the last render. Repeated events share one short-lived worker per sidebar; unchanged locations do not reload. The worker resolves the owning client's live session/window/pane rather than trusting stale hook targets, waits out guarded transitions, validates ownership again before publishing, and remembers linked-session occurrences. Expiring claims recover after an interrupted worker. With no sidebar anywhere, the `follow` and focus-refresh hooks are skipped inside tmux, so a pane or window switch starts no shell at all. This is event-driven, not a permanent polling process.

Use the Window actions menu to mark a window for linking, then select a destination session/object and press `Enter`. Unlike move, link keeps the source occurrence. Use the linked occurrence's action menu to unlink only that session.

The operation uses stable tmux IDs and never overwrites an occupied window index. The same sidebar process remains alive, follows the moved object in global mode, clears move state after success, and reloads the hierarchy.

## Failure diagnostics and launch behavior

Opening performs preflight checks **before unzooming or splitting application panes**: required executables/helper files, tmux capabilities, the actual fzf options/bindings, and private temporary-state creation. Closing an existing sidebar does not depend on those checks succeeding.

- Use **`a`, then `D`** for **Diagnostics** in Tree, Processes, or Buffers. The popup shows versions, dependency/capability results, and the owning client's last recorded failure.
- If the sidebar cannot open, run `./canopy doctor` from the repository root or `scripts/doctor` from a regular tmux pane. It infers the owner only when one client is using that pane. For an ambiguous context, use `scripts/doctor --report CLIENT_TTY PANE_ID`; `--check` provides a preflight-only exit status.
- `canopy doctor` also reports whether `mouse`, `escape-time`, and `default-terminal` are set in a way that could degrade Canopy's mouse resizing, single-key bindings, or ANSI colors. This is informational only: it never changes a setting, and prints nothing when a value is already fine.
- A nonzero data-source exit publishes an informational retry row, not partial source output. **Ctrl-r retries in the same fzf process**. A search query is retained; press Escape to clear it and reveal the error row, then `a` opens diagnostics.
- Unexpected fzf failures report a fixed exit-code summary to the live owner. Normal Ctrl-q/Ctrl-c aborts, successful acceptance, and handled sidebar termination signals are not reported as failures.
- Only the most recent fixed, bounded failure summary and timestamp are kept per owner, in `@tmux_canopy_failure_*` tmux options. These are operational records, not secret storage. No raw stderr, environment dumps, buffer samples, previews, or terminal captures are retained as diagnostics. The source dispatcher stages records in memory, never in diagnostic files.

The sidebar deliberately ignores `FZF_DEFAULT_OPTS`, `FZF_DEFAULT_OPTS_FILE`, and `FZF_DEFAULT_COMMAND`. Customize its documented tmux options instead. Actions use `/bin/sh`, and pane/popup startup uses direct argv rather than the user's default-shell command syntax. Script paths are protected across shell quoting, tmux parsing/format expansion, and fzf bindings; spaces, quotes, dollar signs, commas, and literal tmux-format text in installation paths are tested.

The `>` prompt sends its text with `send-keys -l`, so tmux and the shell never parse it, then presses Enter. Escape or an empty line sends nothing, and a pane that exits while the prompt is open is skipped. Sidebar panes and dead panes get no prompt. Rename prompts preserve commas and treat responses as data, not executable tmux commands or format jobs. A temporary native object option carries the response until it can be applied with literal-format escaping; normal completion, cancellation and handled termination clean it up. Buffer menus use a fixed title so a format-like buffer name is never evaluated as a menu format. Switching views also works when the current view is empty.

After upgrading, reload the plugin/configuration, then **close and reopen an already-running sidebar once** to activate the new fzf environment isolation and bindings. Existing processes continue using their original startup arguments.

### Directory-change refresh

tmux has no directory-change hook: `cd` updates `pane_current_path` without a focus event, so the focus-location worker cannot see a directory-only change. Ctrl-r remains the explicit refresh. For automatic updates after `cd` returns to a Bash prompt, enable the opt-in notifier:

```tmux
set -g @tmux-canopy-directory-refresh 'on'
```

```bash
# once per interactive Bash shell (for example in ~/.bashrc)
source /path/to/tmux-canopy/scripts/directory-prompt.sh
```

The hook uses builtins only when `$PWD` is unchanged. A change schedules `scripts/directory-refresh` with the pane id alone; the helper reads `pane_current_path` from tmux, ignores sidebar/slot panes, coalesces bursts, and sends Ctrl-r without moving the browse pointer or active-location marker. It does not watch mid-command directories (`cd elsewhere && long-job`), non-Bash shells, or remote SSH working directories. See [directory-refresh.md](directory-refresh.md).

## Configuration

Add only the settings you want to change before the TPM or Canopy `run-shell` line. Reload your configuration, then reopen Canopy to pick up new bindings.

```tmux
# Dock and popup
set -g @tmux-canopy-mode 'sidebar' # 'sidebar', 'popup', or 'auto'
set -g @tmux-canopy-popup-threshold '100' # column width below which 'auto' uses popup
set -g @tmux-canopy-popup-width '85%' # popup modal width (% or columns)
set -g @tmux-canopy-popup-height '80%' # popup modal height (% or lines)
set -g @tmux-canopy-position 'left' # or 'right'
set -g @tmux-canopy-width '42' # or '25%'
set -g @tmux-canopy-min-width '24'
set -g @tmux-canopy-max-width '0' # no fixed cap; content minimum still applies
set -g @tmux-canopy-min-content-width '40'
set -g @tmux-canopy-resize-mode 'live'
set -g @tmux-canopy-width-presets '30,42,48'
set -g @tmux-canopy-zoom-action 'refuse' # or 'unzoom'

# Navigation and shortcuts
set -g @tmux-canopy-key 'T'
set -g @tmux-canopy-focus-key 'M-t'
set -g @tmux-canopy-scope 'global'
set -g @tmux-canopy-transition 'slot'
set -g @tmux-canopy-smooth-navigation 'on'
set -g @tmux-canopy-last-window-key 'Tab'
set -g @tmux-canopy-last-session-key 'M-s'

# Agents, notifications, and alerts
set -g @tmux-canopy-agents 'off' # 'on' enables AI agent monitoring by default
set -g @tmux-canopy-notifications 'activity,bell'
set -g @tmux-canopy-notification-target 'sidebar'
set -g @tmux-canopy-silence-seconds '30'
set -g @tmux-canopy-alerts 'off' # desktop, tmux, or both: tell you when an agent needs you
set -g @tmux-canopy-alert-events 'agents' # add bell, silence, or activity for tmux's own alerts
set -g @tmux-canopy-alert-sound 'off' # default or a sound name for desktop alerts
set -g @tmux-canopy-alert-detail 'brief' # full: include the agent's last reply

# Appearance and labels
set -g @tmux-canopy-git-context 'off' # 'branch' to show read-only Git context
set -g @tmux-canopy-directory 'on' # 'off' hides quiet's directory details
set -g @tmux-canopy-directory-refresh 'off' # 'on' + source scripts/directory-prompt.sh: refresh after cd
set -g @tmux-canopy-labels 'tmux' # 'places' names quiet rows by where they are (preview)
set -g @tmux-canopy-appearance 'quiet' # default; or 'folders', 'ascii' (classic still works)
set -g @tmux-canopy-icon-theme 'unicode' # 'unicode' (or 'auto'), 'nerdfont', or 'ascii'
set -g @tmux-canopy-animate 'on' # off: disable the moving WORKING highlight
set -g @tmux-canopy-footer 'on' # off: open sidebars without the action footer; f toggles it
set -g @tmux-canopy-theme 'ansi' # 'ansi', a preset ('catppuccin-mocha', 'nord', ...), 'fixed', or 'mono'
set -g @tmux-canopy-density 'normal'
# Single-pane windows are compact in quiet by default. Uncomment to override:
# set -g @tmux-canopy-compact-single-panes 'off'
set -g @tmux-canopy-selection-style 'subtle'

# Preview and clipboard
set -g @tmux-canopy-preview 'off'
set -g @tmux-canopy-preview-height '25%'
set -g @tmux-canopy-copy-command ''        # override the detected clipboard command
```

Position defaults to `left`; set `@tmux-canopy-position 'right'` for the right
edge. Missing or invalid values use `left`. The setting is read when opening a
sidebar. Close and reopen an existing sidebar to change sides; its position
otherwise stays consistent through window/session navigation, slot transitions,
content layouts, and last-content-pane cleanup.

Width may be a terminal-column count or percentage. The result is clamped between `min-width` and `max-width`, while `min-content-width` prevents the sidebar from squeezing the application area below a usable size. If the window cannot satisfy both minimums, opening is refused; an already-open sidebar closes if a later terminal resize makes those constraints impossible. Percentage widths are recalculated after terminal/window resize events; interactive sidebar resizing remains the preferred runtime width for fixed-width configurations. Temporary narrow-window clamps do not overwrite that preference: it is restored when space permits. Each inactive slot is clamped to its own window's available space. When switching to a window too narrow for both minimums, the dock stays parked in its previous window and follows again into a window that fits.

For mouse resizing that follows the pointer and can grow beyond 48 columns,
use `@tmux-canopy-resize-mode 'live'` and `@tmux-canopy-max-width '0'`.
A zero maximum removes the fixed upper limit; `min-content-width` still reserves
room for application panes. Reload the plugin after changing the resize mode.
The final mouse width is saved for navigation and terminal resizing.

Resize modes control redraw behavior:

| Mode | Behavior |
|---|---|
| `staged` | On the left, the border stays still until release, producing one application resize. On the right, dragging uses native live resizing and saves the final width on release. |
| `preset` | Mouse release snaps to the nearest configured width; `[`/`]`/`w` select presets directly. |
| `live` | Default. Native tmux per-column dragging. This continuously redraws terminal applications and retains the debounced `after-resize-pane` compatibility hook. |

On the left, staged and preset modes defer sidebar resizing until release. On the right, all modes use native live dragging; preset mode snaps to the nearest width on release. This preserves ordinary vertical and horizontal content-border resizing where tmux cannot identify the shared right-sidebar border from mouse-down coordinates. Release may land inside the sidebar or a content pane; the chosen width is saved and follows the sidebar across windows and sessions. A committed resize updates the active sidebar, runtime width, and inactive stable slots once. Staged and preset modes do not launch a shell for each column of mouse movement. Width presets are comma-separated terminal-column values.

Opening on a zoomed pane is refused by default. Set `zoom-action` to `unzoom` to temporarily unzoom, create the sidebar, and restore the original pane's zoom when the sidebar closes.

### Display modes

Canopy supports three display modes configured via `@tmux-canopy-mode`:

| Mode | Behavior |
|---|---|
| `sidebar` (default) | Renders as a dedicated split pane docked to the left or right of the window. |
| `popup` | Renders inside an ephemeral floating modal via `tmux display-popup`. Existing panes and windows are not split or resized. |
| `auto` | Automatically uses `popup` when the terminal window width is below `@tmux-canopy-popup-threshold` (default `100` columns) or when the window is too narrow for content and the minimum sidebar width; otherwise opens as `sidebar`. |

Only one live dock can own a tmux server, in either transition mode or scope.
Another client's dock request is refused before unzoom, width or layout changes;
close the dock from its owning terminal, or choose popup mode in the other
client. Popups remain independently owned and can coexist with the dock.
Opening claims are serialized in tmux's command queue and recover when an opener
dies; the pane publishes its ownership even if the opener dies after splitting.

In popup mode:
- The popup is ephemeral: it exits when closed without leaving any background daemon or process running.
- State is preserved: active view (Tree, Processes, Buffers, Agents), footer visibility, Tree filters (All/Session/Unread/SSH, window-name, and pane-title rules), Agent filters (status and repository root), and collapsed branches are cached per client across popup invocations.
- Closing: press `q` or `Esc` (when not actively editing search input), re-press the toggle key (`prefix + T`), or press `Enter` to focus the selected session, window, or pane.
- Responsive preview: on terminals with 100 or more columns, the preview drawer appears on the right (`right,45%`); on narrower displays, it sits below the list.
- Sizing is configured with `@tmux-canopy-popup-width` (default `85%`) and `@tmux-canopy-popup-height` (default `80%`). Both percentages and column/row counts are supported.

The scope has two modes:

| Scope | Behavior |
|---|---|
| `window` | The sidebar remains attached to the tmux window where it was opened. Switching elsewhere hides it until that window is selected again. |
| `global` (default) | The same sidebar pane follows its owning client whenever that client changes tmux windows or sessions. |

`global` provides the appearance of a sidebar on every window without launching one fzf process per window. The sidebar records the client that opened it, so another attached tmux client does not pull it to a different window. Reload tmux after changing the scope.

Transition modes:

| Transition | Behavior |
|---|---|
| `move` | Move the sidebar with `join-pane`; inactive windows regain full width but applications resize on every switch. |
| `slot` (default) | Lazily create a fixed-width placeholder in visited windows and exchange it with the one sidebar process using `swap-pane`; content dimensions stay stable after the first visit. |

In slot mode, staged and preset resizing commit the live width and all inactive placeholders once. Default `live` mode propagates the final width to inactive placeholders after a 200 ms debounce. Applications in those windows redraw while inactive, so later switching remains resize-free. Closing the sidebar removes all placeholders and restores full-width layouts.

Native resize callbacks are checked against live geometry before publishing the
width preference; an old callback cannot restore an earlier width. A follow hook
that needs no window transition leaves the physical width alone while the
asynchronous save finishes. The balance hook keeps a content-pane shape in a
window option and launches its worker only on a multiple-to-one transition,
including native pane exits. Ordinary resize events update that shape inside
tmux without starting a balance worker.

### Navigation fast paths

Keyboard navigation, tree activation, and fallback follow hooks share `scripts/navigation.sh`. Each request batches client, target, and pane metadata into one tmux invocation instead of issuing per-field queries. Relative next/previous/last/index targets are resolved against the owning client's session, even when another client attached more recently.

- An already-current pane with an up-to-date target and width performs no mutations.
- A same-window pane change only updates the target and selects the pane, unless its sidebar width needs repair.
- Same-session window changes do not call `switch-client`.
- Structural changes acquire the per-client transition lock, reread metadata under that lock, and batch layout/selection commands. Nested follow hooks return while the transition guard is set.
- Window/session selection settles before a fresh destination snapshot and slot exchange. This matters with `aggressive-resize`: hidden windows may retain old terminal dimensions, and tmux's automatic sizing occurs after the selection command queue.
- Canopy reuses destination slots and corrects their width during the swap. It keeps your preferred width even when tmux temporarily shrinks a pane. Switching back requires no resize if the window dimensions and preferred width are unchanged.

These paths do not synchronously reload fzf; a pane change inside the published window repaints at once, and a separate debounced worker publishes window and session changes and any later settled change, without moving the sidebar cursor. Structural navigation suppresses intermediate notification-clear hooks and schedules at most one quiet clear for the final destination when it has unread state. Windows with no unread state do not start notification-clear processes.

### Empty windows and native fallback

When the last regular pane exits (`exit`, Ctrl-D, or `kill-pane`), an internal sidebar or inactive slot no longer keeps that window alive. The existing sidebar is parked without selecting a window or changing window history; internal leftovers are removed, **tmux chooses its normal successor**, and the same sidebar/fzf follows that choice. Confirmed deletion of the last pane from the sidebar uses this path too. No temporary windows or replacement fzf processes are created.

- Background slot-only windows are cleaned without stealing browsing focus.
- A regular dead pane retained by `remain-on-exit` still counts as content; it is not automatically destroyed.
- The previous regular pane is preferred over the first pane when an internal slot/dock was active in the destination.
- `detach-on-destroy` remains tmux-owned. With `off`, the dock can follow native fallback into another session. With `on`, finishing the owning session detaches normally and closes its dock without borrowing space from another session. Existing minimum-width constraints still apply.
- Native layout notifications are filtered in tmux before starting a worker. There is no polling, and ordinary resizing of windows with content starts no empty-window worker.

This concerns **last-content removal**. An explicit native `kill-window` or `kill-session` deliberately kills all their panes, including any sidebar; a process already killed by tmux cannot be preserved.

### Quick launchers

Set up to nine global options in your tmux configuration. For example:

```tmux
set -g @tmux-canopy-launcher-1 'Claude Code|claude'
set -g @tmux-canopy-launcher-2 'Codex|codex'
set -g @tmux-canopy-launcher-3 'Tests|bash tests/run.sh; exec bash'
```

Highlight a pane, window or session and press `a`, then `Q`, then the slot number. Press `q` to cancel. A window or session uses its active content pane, falling back to the first content pane. Canopy opens a new window there and runs the command with Bash. The first `|` separates the menu label from the command, so pipelines work. Use trusted, single-line commands. The window normally closes when the command exits. No commands are configured by default.

### Snapshot rendering and stable selection

The Tree source collects configuration, sessions, window occurrences, panes, and clients in one batched tmux invocation. `lib/tree-render.awk` reads UI state once, builds relationships and notification totals in memory, then emits a complete tree. There are no per-row tmux queries, collapse-state greps, or hostname processes. Control bytes in names, paths, titles and custom icons are replaced before parsing; display text cannot inject snapshot fields or ANSI controls. Recognized apps and agents are described once in `lib/apps.tsv` (command aliases, icon keys, labels, agent kinds, glyphs, colors, and hosted Node/Bun packages); the shell, awk, and Python consumers all read that registry, so adding an alias or app does not require matching edits in each script.

The sidebar uses `reload-sync` to replace completed lists rather than displaying partial builds or clearing the current screen first. Its generated header and footer are published separately from selectable rows and updated explicitly, avoiding input-header reset redraws and stale headers on empty views or source recovery. Each row has an action token, visible text, and a hidden stable identity. `--track --id-nth=3` preserves selection through renames, changing badges, and reloads. Linked pane identities include their session occurrence; Enter and collapse use that occurrence without changing the native pane action token. If the selected object disappears, fzf falls back to a remaining row. Search examines the visible text, not the hidden IDs, and queries survive refreshes.

This is an on-demand snapshot, not a polling daemon or a persistent metadata cache. Standalone source callers retain the legacy two-column, newline-delimited output; `sidebar-source --stable` enables the hidden identity column. Add `--read0` for NUL-delimited records, where visible text may contain a newline. New sidebar processes select this protocol through `TMUX_CANOPY_RECORD_FORMAT=nul` and fzf `--read0`; all views and reloads use it consistently. Old running sidebars retain flattened newline records until reopened, so upgrading scripts does not corrupt their lists. Reopen an existing sidebar after upgrading its fzf bindings.

Live UI renders carry a private generation token. A background focus snapshot
that finishes after a newer render is discarded rather than reloading an old
tree or replacing its header. This adds no resident worker or per-pane query.

#### Measured refresh costs

A private Linux server measurement on 2026-10-14 used tmux 3.7c, fzf 0.74.4,
Bash 5.3.9 and GNU awk 5.3.2: 10 sessions, 30 windows, 76 content panes and six
working Claude fixtures, plus an attached 160×44 sidebar. Agents were enabled,
density detailed, and Git context/preview disabled. Nine untraced source samples
followed two warmups; three separate Linux ptrace samples counted successful
execs and descendant forks. An independent tmux wrapper agreed with the counts.

| Source profile | Before median (range), ms | Current median (range), ms | Execs, before/current | Forks, before/current | tmux calls, before/current |
|---|---|---|---|---|---|
| Tree, animation off | 156.5 (136.4–180.6) | 163.8 (149.9–184.3) | 9 / 9 | 22 / 22 | 2 / 2 |
| Agents, animation off | 197.1 (163.7–216.0) | 216.2 (192.9–272.3) | 11 / 11 | 16 / 16 | 3 / 3 |
| Tree, animation on | 174.9 (164.9–180.6) | 191.3 (162.9–213.3) | 16 / 16 | 32 / 32 | 4 / 4 |
| Agents, animation on | 221.3 (199.7–251.1) | 223.5 (201.3–259.6) | 18 / 18 | 26 / 26 | 5 / 5 |

Execs include interpreter/env chains; forks include command-substitution shells
but exclude the harness's root fork. Animation-on includes scheduling, not later
server-dispatched animator execution. Source timing includes process startup and
output collection, not the UI repaint. These are not comparable to the older
roadmap's “program” count without the same tracing definitions.

Five samples per route also exercised the real attached sidebar without plugin
hooks, dispatching each event explicitly to isolate its cost. Time ended when a
changed marker reached the client's PTY, not when physical pixels were displayed.

| Ctrl-r route, animation off | Before median (range), ms | Current median (range), ms |
|---|---|---|
| Tree | 198.9 (189.0–232.8) | 231.4 (185.9–235.3) |
| Agents | 245.2 (232.0–284.5) | 283.1 (231.5–340.5) |

The source process/tmux-call budgets are unchanged; these noisy wall-time samples
do not establish a computation speedup. The stability improvement is eliminating
the blank paint and redundant input-header resets, with a separate terminal-stream
regression check. When these were sampled, general focus refresh waited 75 ms and
agent refresh 120 ms; pane changes inside a window now repaint on the first event
and use the 75 ms wait only to catch later ones. Agent refresh still waits 120 ms. Settled-width refresh waits 60 ms; explicit settled focus has
no debounce.
Subtracting those waits still leaves startup, dispatch, fzf and scheduling costs,
not pure computation time.


### Notifications

Notification sources are comma-separated:

| Source | Badge | Trigger |
|---|---|---|
| `activity` | Amber `●` (`*` in ASCII) | Output appears in another tmux window |
| `bell` | Amber bell (`B` in ASCII) | An application emits a terminal bell |
| `silence` | Amber `◷` (`~` in ASCII) | A monitored window is silent for the configured interval |
| `none` | - | Disable notification hooks |
| `all` | all | Enable every native provider |

Choose exactly where native alerts are presented:

| `@tmux-canopy-notification-target` | Behavior |
|---|---|
| `sidebar` | Show alerts only in the sidebar and suppress tmux's activity/bell status styles |
| `status` | Keep tmux status-bar alerts and disable sidebar alert hooks/rendering |
| `both` | Show alerts in both places |

The default is `sidebar`. Original `window-status-activity-style`, `window-status-bell-style`, and alert-action values are saved and restored when switching modes. The `status` and `both` modes set configured alert actions to `other` so tmux actually marks background windows. Custom status formats that explicitly contain `#F`, `#{window_flags}`, or alert conditionals must omit those expressions if strict sidebar-only display is desired; tmux does not expose a separate hook-only alert flag.

Native tmux alert hooks record provider state only when tmux supplies a live, non-sidebar, non-placeholder pane and its owning window. Events without a valid open terminal pane are ignored. No process scanner, Git poller, agent API, or external desktop event can create a notification in the default model. Desktop and tmux alerts are separate and add no badge of their own; see [Alerts](#alerts).

A single bold amber badge sits immediately after the name. Expanded branches show badges on affected panes, without repeating the alert on their ancestors. Collapsed windows count unread panes; collapsed sessions count unread windows. Counts appear only above one, and multiple providers on one target count once. A bell takes priority over activity, then silence; previews list all recorded types. A window-level alert with no remaining flagged pane stays visible on the window until cleared. The green active-location marker is unchanged.

The hooks record provider state on the affected pane and window. Press `u` to clear the selected pane's window, window, or whole session; press `U` to clear all unread state. The tree aggregates unread windows into session rows and clears transient state when the owning client focuses that window. Sidebar, placeholder, dead, missing and wrong-window event sources are ignored.

Notification clearing uses one metadata snapshot and one batch of necessary mutations, rather than traversing panes once per provider. Native selection hooks check unread flags before launching a shell and share a window-scoped clear claim. Navigation suppresses intermediate hooks and requests one final quiet clear. Manual sidebar clear actions use their existing single reload rather than scheduling a second refresh.

Changed notifications share one short-lived 120 ms refresh worker. The claim is acquired inside tmux's command queue; duplicate events are rechecked there before changing state. Claims expire after two seconds so a killed worker cannot permanently block future refreshes. Distinct pane-only options (`@tmux_canopy_notice_pane_*`) prevent panes from inheriting a window's aggregate unread badge; the previous pane option names are maintained and cleared for compatibility. Unread state is still server-wide, not per-client.

The option model is provider-neutral: each notification provider owns a namespaced pane/window state key while rendering and aggregation are centralized. Git branch context is a separate, opt-in snapshot read, not an unread notification or a persistent tmux option on each pane.

### Appearance

`@tmux-canopy-appearance` defaults to `quiet`, described below: sessions,
windows, and panes in tmux's order with directories as details. `folders` (the
default before 0.2, also accepted as `places`) groups panes by working
directory and shows folder and application icons. Session symbols (`◈`) and
window symbols (`▣`) distinguish tmux objects from folders; windows show their
index (`▣ 1:server`) and panes show their index before the command (`0:claude`).
These numbers are tmux indexes, not agent counts. Window names are bold at the
current location. Window folds hide their panes inside each directory group
and show pane counts and rolled-up attention. ASCII uses `S` and `W`; Nerd Font
and custom session/window icons are respected. `quiet`, the default, follows
tmux's own structure instead of grouping by folder, with the same
sessions, windows, panes, folds, filters, actions, agent rows, and selection
identities.

In `quiet`, sessions, windows, and panes appear in tmux's order and each window
appears once, even when its panes are in different directories. A directory, and
its Git branch when enabled, is a dim detail at the right of the highest row whose
panes all share it: the session heading when the whole session is in one
directory, otherwise each window whose panes agree, otherwise each pane of a mixed
window. Nothing mixed claims one directory or branch. On a narrow row the detail
gives way first: the branch is shortened, then dropped, then the directory, so the
name and marks always fit. Sessions are bold one-line headings (the one you are in is bold and accent-coloured), each followed by a
dim rule to the right edge (or to its detail) that separates it from the session
above, so a selection never covers a blank line. Session glyphs are tmux green; the
session you are in has a full green glyph and an accent-coloured name, and the others
have a dimmed glyph. A window holding one
pane is a single row with the pane's icon and, when the window is named something
else, its command (`@tmux-canopy-compact-single-panes 'off'` keeps separate pane
rows). Pane names start right of their window's name and line up whether or not
they have an icon. A shell idling at its prompt, other than your current pane and
with no activity, bell, or silence to report, is dimmed, and plain activity is a
dim mark so bells, silence, and agents waiting on you keep the amber. A folder
folded in another appearance does not hide panes in `quiet`. Every appearance uses a
short header naming only the open view instead of a permanent tab strip:
`Tree · All`/`Agents · All` (`Tree | All` with ASCII icons), `Processes`, or
`Buffers`. The Agents header counts agents in each state (`◆1 ✕1 ▷2 ✓1 ○1`),
shortened to the most urgent state and total (`◆1/5`) when narrow. The `quiet`
Tree header carries the same global summary and shows an `A enable agents` hint (the
key in the accent colour, as in the footer) when awareness is disabled. Processes and Buffers put their row count on the right
(`12 processes`). Every appearance and view uses the responsive action footer
described above instead of workspace or agent counts. In Tree view, `quiet`
subdues guides, uses small chevrons for folds, places the green active-pane dot
beside its name (`>` with ASCII icons), and right-aligns agent attention and
unread notices as separate marks. A waiting subagent can raise its parent's
mark; unverified process detection never claims a confirmed state. Git branches,
when enabled, are part of the directory details above. `f` and
`@tmux-canopy-footer` control footer visibility.

`ascii` is `quiet` without Unicode glyphs, the same as
`@tmux-canopy-icon-theme 'ascii'`; use the icon theme with `folders` for the
grouped layout in ASCII. `classic`, the
earlier window-first tree, is still accepted for existing setups.
`@tmux-canopy-icon-theme` and `@tmux-canopy-theme 'mono'` also work with `quiet`.
Reload the plugin after changing `@tmux-canopy-appearance`, then reopen the
sidebar. A running sidebar can be refreshed with `Ctrl-r` after its normalized
appearance option has been updated.

`@tmux-canopy-animate on` (default) adds a moving reverse-video highlight
band across visible `WORKING` / `wrk` status words while an agent is working. The
compact working marker breathes as a low-contrast accent-colored dot rather than flashing an
arrow.
Frames come from a cached tree snapshot, not a full tmux rescan, at
about 6-7 updates per second. A short-lived worker starts only when a working
row is drawn and exits when none remain, the sidebar closes, the view leaves
Tree/Agents, the theme is `mono`, or the option is off - no permanent ticker.
While the sidebar has focus the animation runs at a third of the speed and
holds still for about two seconds after any key, click, or scroll, so input is
never lost to a frame reload; full speed returns when you move to another pane.
Requires agent awareness. Set the option to `off` and reopen the sidebar to
disable it.

`ansi` (default) inherits fzf chrome and tree semantic accents from tmux when
those styles have real colors:

| Role | Override option | tmux source under `ansi` (first usable) | Used for |
|---|---|---|---|
| Accent | `@tmux-canopy-color-accent` | `pane-active-border-style` → `status-style` → `message-style` fg | pointer, prompt, header accent, working badge |
| Active | `@tmux-canopy-color-active` | `pane-active-border-style` fg | green `●` / `▶` |
| Attention | `@tmux-canopy-color-attention` | `message-style` → `message-command-style` fg | `!` / `◆` needs-input / warnings |
| Error | `@tmux-canopy-color-error` | classic red (`1`) unless overridden or from a preset | interrupted `✕`, armed delete, dead panes |
| Muted | `@tmux-canopy-color-muted` | light/dark gray from `status-style` bg luma (or `245`) | tree guides, paths, secondary metadata, labels |
| Selection bg | `@tmux-canopy-color-selection-bg` (or `@tmux-canopy-selection-background`) | `status-style` bg when hex or 256-color (≥16) | subtle `bg+` |
| Selection fg | `@tmux-canopy-color-selection-fg` | terminal default (`-1`), or luma-contrasted dark/light on `solid` | selected-row `fg+` |
| Foreground | `@tmux-canopy-color-fg` | terminal default (`-1`) | base `fzf` / preview foreground |
| Border | `@tmux-canopy-color-border` | `pane-border-style` fg | border source, scrollbar/label fallback |
| Sidebar bg | `@tmux-canopy-color-sidebar-bg` | derived for named presets: accent 6% over the preset background | dock body, list, gutter |
| Header bg | `@tmux-canopy-color-header-bg` | accent 12% wash over the dock base | fzf header and search input band |
| Footer bg | `@tmux-canopy-color-footer-bg` | accent 5% wash over the dock base | fzf footer band |
| Preview bg | `@tmux-canopy-color-preview-bg` | accent 4% wash over the dock base | preview drawer background |
| Dock border | `@tmux-canopy-color-sidebar-border` | border mixed 50% with accent | fzf dock border |
| Path | `@tmux-canopy-color-path` | readable secondary text derived from muted | working-directory paths |
| Guides | `@tmux-canopy-color-guide` | readable secondary text derived from muted | tree stems, branches, session rules |
| Folder | `@tmux-canopy-color-folder` | readable accent | folder icons and directory groups |
| Session | `@tmux-canopy-color-session` | readable active | session glyph and current-session heading |
| App icons | `@tmux-canopy-color-icon-{blue,yellow,red,cyan,purple,neutral}` | named presets map these to readable theme roles (`accent`, `attention`, `error`, `active`, `accent`, `muted`); `ansi` keeps its classic terminal palette | recognized application icons |
| Text roles | `@tmux-canopy-color-{accent,active,attention,error,muted,fg,selection-bg,selection-fg}` | preset roles or inherited tmux styles | selection, status marks, labels, prompt and preview chrome |

Named presets use a theme-derived tinted dock: the body is a 6% accent wash over the preset
background, the header uses a 12% wash, the footer 5%, the preview drawer 4%, and the dock border
mixes the accent 50% with the theme border. `@tmux-canopy-color-sidebar-bg` pins the body to an
explicit `#RRGGBB` and derives the bands from it; use it to opt into a tinted dock in `ansi`.
The band and dock border options above override those derived values individually, while
`ansi` without a sidebar-bg override, `fixed`, and `mono` keep the transparent terminal background
because Canopy cannot know the terminal's own background from tmux styles.

Default secondary/component colors are contrast-checked against the resolved dock surface:
`muted`, `path`, `guide`, `folder`, `session`, and preset icon defaults are lifted toward the
foreground/white or black until they have enough luma separation to read. Explicit
`@tmux-canopy-color-*` overrides are used verbatim, including the raw palette comment color if you
choose it; set `@tmux-canopy-color-muted` to restore a palette's exact secondary role. `fixed`
keeps the classic ANSI palette and ignores color overrides, and `mono` disables color styling
while preserving every component's option for other themes.

Named built-in presets set every semantic slot and dark/light polarity without depending on tmux status-bar colors. The `dracula` preset follows the official Dracula palette: background `#282a36`, selection `#44475a`, foreground `#f8f8f2`, comment `#6272a4`, red `#ff5555`, orange `#ffb86c`, green `#50fa7b`, and purple `#bd93f9`.

- **Dark presets:** `catppuccin-mocha` (alias `catppuccin`), `catppuccin-macchiato`, `catppuccin-frappe`, `tokyo-night`, `tokyo-night-storm`, `dracula`, `nord`, `gruvbox-dark` (alias `gruvbox`), `github-dark`, `rose-pine`, `rose-pine-moon`, `kanagawa`, `everforest`, `one-dark`, `solarized-dark`.
- **Light presets:** `catppuccin-latte`, `tokyo-night-day` (alias `tokyo-night-light`), `gruvbox-light`, `github-light`, `rose-pine-dawn`, `solarized-light`.

Per-role `@tmux-canopy-color-<role>` options accept `#RRGGBB`, `0`–`255` (`colourN`), or named 16-color ANSI tokens, and layer on top of `ansi` or any named preset. `mode-style` is not an accent: its foreground is chosen for text on the mode highlight, and on a dark theme that is often the background color itself. A foreground that does not contrast with the status background is skipped. On a dark status background, secondary text and icon defaults are lightened to stay readable; on a light status background (or light preset), they become dark enough to read, and `solid` selection picks contrasting dark or white ink from the accent's brightness. Very dark inherited selection backgrounds are lifted and very light inherited selection backgrounds are shaded so the selected row stays visible, while explicit `@tmux-canopy-color-selection-bg` / `@tmux-canopy-selection-background` values are used verbatim. Empty or `default` slots keep fixed ANSI fallbacks. The semantic role overrides (`accent`, `active`, `attention`, and `error`) style the fzf chrome, Tree and Agents rows, view headers, and agent preview states; the Agent inspector and Agent list drawer inherit `@tmux-canopy-color-muted` for secondary text. Colors are sampled when the sidebar opens; close
and reopen after changing a theme or color override (`Ctrl-r` does not restyle chrome).
`fixed` always uses the classic cyan/green/yellow/red/gray palette (ignoring tmux styles and color overrides). `mono` disables
source styling. Density may be `minimal`, `normal`, `compact`, or `detailed`:

- **Normal (default):** At 31 columns or fewer, rows show commands and statuses.
  From 32 to 55 columns, directory names appear inline once per adjacent group.
  At 56 columns or more, the directory moves to a subdued second line. Shared
  directories appear once on the window row when all visible panes match, or
  beneath the first pane of a matching adjacent group. A directory uses its
  basename, adding parent names when two distinct paths would be ambiguous;
  wide views also show one parent for context. Titles appear when room permits.
- **Minimal:** Single content pane windows combine window and pane into one row.
  Multi-pane windows keep one row per pane; directory lines and ordinary
  pane counts are hidden. Filtered pane counts appear on collapsed windows.
  Titles appear only when they fit. This preset includes the effect of
  `@tmux-canopy-compact-single-panes on`.
- **Compact:** One line per pane, retaining each shortened directory inline.
- **Detailed:** Two lines per pane, retaining the full path, pane index, and
  useful title. Long lines are clipped; the preview provides more room. In the
  default `quiet` layout an expanded session becomes a card too: when every
  visible pane shares one directory, the directory and branch it would show at
  the right edge take their own line under the session name, aligned with it,
  so the name keeps the whole heading. A folded session, a session whose panes
  are in different directories, and the other densities keep the single row.

The active pane has one green dot. Its session and window names are bold. The
selected row keeps the background highlight and a one-cell accent bar (`▌`, or
`>` with ASCII icons). A minimal combined window
row carries the dot when it contains the active pane. The default and folders
appearances show application icons, and folders adds folder icons; ASCII mode
uses text markers.
Explicitly configured icons remain in both. Expanded branches omit pane/client
totals unless a Tree filter is active.
An ordinary collapsed window shows a muted pane count at the right edge when
it hides more than one pane. Expanded windows, including adjacent panes that
share one directory label, show no pane count. A collapsed filtered window
shows matched and total panes beside its name.
Collapsed branches keep counts that explain hidden children and notifications.
Linked and synchronized state remains visible. Every displayed object keeps its
stable action identity. The full directory is available in pane preview and
Ctrl-g global quick switch. Tree search matches the directory text shown in
its current width; Ctrl-g searches full paths even when they are hidden.

#### Place labels (preview)

`@tmux-canopy-labels 'places'` names each `quiet` row by what tells it apart instead of tmux's window name, which for an idle window is just `zsh`. The default, `tmux`, keeps tmux's names.

- The session heading carries the session's own directory and branch, from where the session started (`session_path`), so rows only say where they differ from it. A session started in your home directory shows none.
- A window you named yourself (with `rename-window` or `r`, which turns off tmux's `automatic-rename`) keeps that name.
- Otherwise a row is named by where it is: ` docs` for a subfolder of the session's directory (its branch only when it is a different repository), and ` notes` or ` canopy-footer ⎇ feature/x` for anywhere else. Without Nerd Fonts these are `docs/` and `↗ notes`, or `[notes] @feature/x` in ASCII. A session started in your home directory names every place this second way.
- A row in the session's directory is named by its program (`claude`, `nvim`), or, for an idle shell, by the directory itself, dimmed. A pane in its window's directory with only a shell reads `shell`.
- When a place names the row, a running program is shown dim on the right, ahead of agent and notice marks. A window with panes in several places is named after its first pane's, with a count of the others (` logs +1`); a window in the session's directory is named by the first program running there (`claude +1`).
- On a narrow row the branch gives way first, then the program, and then the label is shortened; marks always stay.

The setting changes only what the sidebar shows; tmux's own window names and your status line are untouched, so a window can have one name in the sidebar and another in the status line. The pane preview starts with tmux's name (`work:3 zsh · %12 · …`) to connect the two. If you have changed tmux's `automatic-rename-format`, you have already chosen how windows are named, so place labels keep tmux's window names and label only panes.

To have tmux itself name windows this way everywhere, status line included, set its format instead of using Canopy's labels:

```tmux
set -g automatic-rename-format '#{?#{m:*sh,#{pane_current_command}},#{b:pane_current_path},#{pane_current_command}}'
```

Press `Ctrl-r` after changing either setting by hand.

#### Git branch context

Set `@tmux-canopy-git-context 'branch'` to show read-only branch labels; the default `off` starts no Git process. Attached branches are read directly from `.git/HEAD` (including linked worktrees and submodules), and detached commits and unexpected layouts fall back to `git`. `@tmux-canopy-directory 'off'` hides the directory details in `quiet`, leaving the branch alone (`⎇ main`) when branch labels are on; folder rows in the other appearances are unaffected.

Canopy registers two tmux commands for switching these while tmux runs: `canopy-branch` and `canopy-directory`. Type them at the command prompt (`prefix :`) or run `tmux canopy-branch` from a shell. Each toggles its setting and refreshes every open sidebar, then shows a short message. They are command aliases at indexes Canopy owns (`command-alias[9100]` and `[9101]`), replaced on each plugin load and listed by `canopy doctor`; aliases of your own are untouched. tmux does not pass an alias's arguments to a shell command, so they toggle; for an explicit state use the settings or `canopy details branch|directory on|off|toggle`. A change made this way lasts until the plugin reloads, which applies the values in your configuration. For each non-internal, live pane, Canopy walks upward from its snapshot `pane_current_path` to find a `.git` directory or file (including linked Git worktrees). It queries `git symbolic-ref --short HEAD` once per distinct discovered repository root path on each reload; a detached HEAD also uses `git rev-parse --short HEAD` and displays `detached@<commit>`. Non-repository paths, inaccessible paths, Git errors, and missing Git simply have no label. No `git status`, working-tree scan, hook, daemon, or repository mutation is involved.

In the directory-grouped appearances, the label appears on the directory row (`⎇ feature/name`, or `[git:feature/name]` in ASCII). In `quiet`, it follows its directory as a right-aligned detail on the highest row whose panes share it, shortened when space is tight. In other appearances it appears beside the relevant pane/combined window row when width allows; the pane preview shows its full branch, and `Ctrl-g` quick switching includes it. A pane in a different repository in the same window keeps its own branch; sessions and mixed windows do not claim one branch. Git labels do not displace existing narrow-row content or alter tree identities, folds, filters, notifications, or agent badges. Git branch names and detached commits are not interpreted as shell commands or tmux formats.

Changing this option or switching branches takes effect on the next Tree reload; press `Ctrl-r` if nothing else triggers one. A directory-only change can likewise require `Ctrl-r` (see [directory-refresh.md](directory-refresh.md)). A directory whose control bytes have been replaced in the tmux snapshot may not resolve reliably and is unsupported for Git context. This setting does not install Git or add worktree actions.

#### SSH connection context

When a pane's foreground command is `ssh`, `slogin`, `autossh`, or `mosh-client`, Canopy shows the remote destination (`⇄ host` or `⇄ user@host`, `[ssh:...]` in ASCII) in place of the frozen local directory and local Git branch. If the remote shell reports `[user@]host:path` in `#{pane_title}` (and the host is not a stale local title), the remote folder appears alongside the target (`⇄ user@host:dir` in normal/compact density, or the full remote path in `detailed` density and previews). In `quiet`, shared SSH targets roll up to the window row or session heading rule just like shared directories; in `folders`, panes group under `⇄ target`; and `Ctrl-g` quick switching and pane/window/inspector previews include the SSH destination. Detection runs only when an SSH pane is present in the snapshot (walking `/proc` on Linux or caching the live `ssh` PID on macOS/BSD so steady-state refreshes start no extra processes).

Paths use the terminal's default foreground with dim styling rather than a
fixed light text color. Lines do not wrap or horizontally scroll on selection.
fzf handles final ANSI/Unicode cell clipping. To change density at runtime, set
`@tmux-canopy-density` and press `Ctrl-r`; the selected object remains selected.

Selection styles are `subtle`, `solid`, `reverse`, or `pointer`. The default subtle
style highlights the selected logical entry with a dark-gray background
(palette index 236), or the tmux status background when `ansi` inherits a
256-color or hex status `bg`, preserving application/notification foreground
colors without underlining. Set `@tmux-canopy-color-selection-bg` (or
`@tmux-canopy-selection-background`) to `#RRGGBB`, a `0`–`255` palette index, or
a named ANSI color to override verbatim; unset or invalid values use the theme
default. Reopen the
sidebar after changing selection or theme options. `pointer` keeps selection text
unchanged, `reverse` uses reverse video, and `solid` fills the row with the accent color and contrasting dark or light text (overridable via `@tmux-canopy-color-selection-fg`).
Monochrome mode overrides these colors and uses fzf's monochrome selection. The header
names only the open view (`Tree`, `Agents`, `Processes`, or `Buffers`) rather than
spending space on a permanent tab strip. Tree includes its filter (`· All`,
`· Session`, `· Unread`, or `· SSH`; `|` with ASCII icons), Agents includes its status filter and `+R` when a repository rule is active, with a state summary on the right when space permits. Processes and Buffers put their row counts on the right. Labels and summaries shorten
when space is tight; all view shortcuts remain in help.
Pending `MOVE`, `LINK`, or `DELETE` operations remain visible. The search input appears
only after `/` and disappears on `Esc`; fzf counters and the top separator are
hidden. Tree rows use branch guides and the ASCII fallback uses plain-text
equivalents. Colored application icons apply in the quiet and folders appearances.

### Preview

Preview may be `off`, `on`, or `auto`. It starts hidden. `p` toggles the drawer in navigation mode without closing the sidebar. `auto` shows it only when the sidebar is at least 28 rows tall. While editing a search query, `p`/`P` remain text input, like the other letter shortcuts.

The drawer keeps a consistent configured height (25% by default) while browsing. Output is **clipped, not wrapped**: a source terminal row remains one preview row, with terminal-cell/ANSI handling delegated to fzf rather than byte truncation. Pane previews have a compact two-line heading and use `FZF_PREVIEW_LINES`/`FZF_PREVIEW_COLUMNS` to fit the available drawer; window and session rows list their summary above a live terminal snapshot of their active content pane when rows remain (including compact single-pane windows). Shell/log snapshots show recent physical rows through the cursor, rather than a fixed 80-line dump or mostly empty screen bottom. Alternate-screen TUIs and common full-screen commands show a cursor-centered slice of the current screen, without shell scrollback. `[recent crop]` or `[screen crop]` identifies a cropped snapshot.

`Shift-p` opens an 85%-wide, 80%-high native tmux popup for the selected object. It uses `less -R -S` in secure mode: arrows scroll vertically/horizontally and `q` closes it. TUI snapshots include the whole current screen; shell snapshots include up to 300 recent physical rows. Popup sizing uses its own PTY dimensions, not the narrow drawer's inherited dimensions. Buffers and session/window/process metadata can also be inspected there.

#### Choosing a drawer mode

Press `i` in the dock to open the drawer and cycle through the available modes (with agent mode on, `Terminal preview` -> `Agent inspector` -> `Agent list`, plus `SSH list` whenever at least one SSH pane is open; with agent mode off, `i` toggles `Terminal preview` and `SSH list` when an SSH pane is open). Press `p` to hide or show the drawer without changing modes.

| Mode | What it shows |
|---|---|
| Terminal preview | A snapshot of the selected pane or details about the selected object |
| Agent inspector | The selected pane's status, task, and pending request. A single-pane window selects its pane. |
| Agent list | Counts and agents across all sessions, ordered by waiting or interrupted, working, unread activity, then idle or detected |
| SSH list | Active SSH panes across all sessions grouped by destination host, showing `session:window[.pane]`, window name, remote folder, active `●`, and unread badges |

The agent list shows each pane's location (`session:window.pane`), agent name, status or question, and unread badge. The SSH list groups open connections under their `⇄ user@host` target, prioritizing hosts with unread notices or the active pane when space is short. An overflow count indicates more rows than fit.

The dock remembers the mode until it closes. Turning agent mode off keeps `SSH list` if selected and otherwise returns to Terminal preview. Popup mode always uses Terminal preview, on the right at 100 columns or wider and below otherwise. `Shift-p` always opens the enlarged terminal preview.

#### Reading the inspector

The inspector follows your highlighted row. Changing focus in a content pane updates the green `●` (`>` in ASCII); the inspector moves with it while the highlight is on the live row and otherwise keeps the agent you were inspecting. Nested agents inside another agent or a foreground application such as `nvim` don't replace the parent pane's identity.

- **Status and request:** The card shows the agent, state, and active or most recent tool when space permits. A pending question or command appears below. Short drawers prioritize status and requests. Increase `@tmux-canopy-preview-height` to see more.
- **State duration:** `In state 3m` measures time since the last reported status change, updated when the card renders. Repeated reports in the same state keep the original start time.
- **Exchange:** `set -g @tmux-canopy-inspector-exchange on` opts in to Claude Code and Codex excerpts from subsequent parent hooks. The inspector shows `You` and `Reply` when supplied, with pending requests taking priority. Each excerpt is a single line of up to 300 characters plus an ellipsis, clipped to the drawer width. A new prompt clears the previous reply. Canopy reads no transcript files. Excerpts may include secrets and are stored in pane options accessible to other clients on the server. Switching the option off hides excerpts on redraw and clears stored text on the next report. The default is off.
- **Source and age:** `lifecycle hook · 12s` or `plugin · 12s` tells you when the last report arrived, not how long the agent has waited. Check the live agent before acting on a [stale or unverified request](#missing-agent-reports).
- **Location:** The card shows the directory and `session:index window`. Enable [Git context](#git-branch-context) for the branch and a change summary such as `2 changed (+15 −3)`.

Without a report, a detected agent shows **Detected** and `snapshot only`. Only then can Canopy label a visible prompt **Possible input requested (unverified)**. Fresh and stale reports never use screen text to infer requests. Panes without a supported agent show **No agent** with the command, directory, and location.

### Agent lifecycle adapters

**Detection** finds running agents. **Adapters** report what they're doing. See the [support table](../README.md#ai-agent-monitoring) for the events each agent provides.

1. Press `A` in Canopy, then `4` to see running agents. This choice applies to your tmux client. Set `@tmux-canopy-agents on` to start new clients in agent mode.
2. From the repository root (`~/.tmux/plugins/tmux-canopy` with TPM), run `./canopy setup` with Python 3. Choose specific agents or enter `detected` for all detected integrations.
3. Restart the affected agents inside tmux. In Codex, review and trust the hooks with `/hooks`. In OpenCode 2, check `/plugins`.
4. Select an agent pane and press `i` to inspect its latest report.

Pressing `A` again hides agent state, stops process scans for this client, and returns you to Tree if you were in Agents. Installed reporters still receive events. Use [integration commands](#managing-integrations) to remove them.

#### Missing agent reports

Run `./canopy doctor` to check tmux, test each reporter against a simulated tmux server, and see live agent processes and report ages.

| Symptom | What to check |
|---|---|
| Agent appears as `[process]` only | Run `./canopy integration status` to check the executable, config path, and installation. Restart the agent after installing hooks and trigger a new turn. |
| Agent runs in a sandbox or shared service | Check access to the tmux socket and environment. Canopy ignores ambiguous pane matches. See [hooks without a pane](#hooks-without-a-pane). |
| Inspector says **Stale report** | Check the live pane before acting. After 15 minutes without an update, the old request no longer counts toward attention summaries, filters, or `n` jumps. |
| Inspector says **unverified** | Canopy inferred a possible request from visible terminal text. Check the agent itself for confirmation. |

#### Reading agent status

The default `quiet` layout uses compact symbols. In `folders` and `classic`, a detected process shows `[process]` until a report arrives. Canopy checks the pane PID, agent PID and start time, and agent session before displaying a report.

Fresh reports show `WORKING`, `NEEDS INPUT`, `READY`, `TURN ENDED`, `SESSION ENDED`, or `INTERRUPTED`. Below 36 columns the labels shorten to `wrk`, `req`, `rdy`, `end`, and `int`. The `·hook` marker identifies hook reports. OpenCode uses `·plugin?` because its server plugin may see other sessions.

The row shows the report age until it expires. The inspector keeps the age and marks old requests as stale; the tree dims them. A reported approval request may already have been answered. A turn ending doesn't prove the task is complete.

A collapsed window or session rolls up its descendants' hook-reported agent state into one badge, separate from unread terminal notifications, in priority order: an amber `◆` (`!` in ASCII) with a count means at least one descendant needs input (an approval or a question); a red `✕` (`x` in ASCII) means one was interrupted, and shows beside the `◆` when both are present; otherwise a cyan `▷` (`+` in ASCII) means descendants are working; otherwise a dim `✓` (`d` in ASCII) means descendants finished (ready, turn ended, or session ended). Reports the drawer calls unknown are not counted. This summary appears in both Tree and Agents views, disappears once every affected pane is expanded into view (each pane already carries its own state mark or status word there), and is unaffected by clearing unread notifications.

Claude Code, Codex, OpenCode, Cursor Agent, and Antigravity subagents appear as read-only lines beneath their parent pane in Tree and Agents views, in every appearance (including the default quiet layout), each with their type and status. OpenCode child sessions use their configured agent and title; they begin unmarked until OpenCode reports `busy` or `retry`, then show `WORKING`, `NEEDS INPUT`, or `DONE`. A completed OpenCode child remains through the current turn and is removed when the parent advances or the child session is deleted. When a parent turn ends or is interrupted without running background tasks, any leftover `working` or `unknown` subagent entries whose stop hook was missed are marked `done` (while any subagent still waiting on input remains actionable). Claude Code can tag tool and permission events with the subagent's `agent_id`; Codex attributes child events only when they include that ID. A tagged subagent approval request is attributed in the drawer. The matching reply or tool event clears it, and stopping that subagent also clears it. A subagent waiting on input counts toward the `◆` roll-up and is a target for `n`; selecting its line focuses the parent pane.

An agent pane whose adapter reports **needs input** gets a dim line beneath it, above any subagent lines, with what it asks for: the command it wants to run, followed by its own description or question when that says more than that it wants approval (`make test · Run the tests`). The line is clipped to the sidebar's width; the inspector (`i`) places the request and command beneath the identity card, still without wrapping. It disappears with the request and, like subagent lines, needs multi-line rows, so compact density leaves it out. Press `>` on the pane to type a reply without leaving the sidebar. At most eight are kept per pane. Subagent lines require multi-line rows and are omitted in compact density, where the pane row shows a count such as `+2` instead. Reinstall the relevant integration and restart its agent to receive its current hooks or plugin events.

The default `quiet` Tree header carries the agent summary. In every appearance,
the footer remains an action rail until higher-priority context replaces it:
`◆ Claude Code waiting  n go  > reply` when one agent needs you
(`◆ 2 waiting  n next  > reply` for more, or `◆ Claude Code waiting  ✕1  n go  > reply` when an interrupted agent is also present),
`✕ Claude Code interrupted  n go  > reply` when one agent is interrupted (`✕ 2 interrupted  n next  > reply` for more),
`Moving  ↵ move here  c cancel` during a move,
`Linking  ↵ link here  c cancel` during a link,
`x again within 5 s to delete` while deletion is armed, and
`Esc clear  Enter focus` while searching. The normal view-specific actions
return when that state clears.

#### Jumping to a waiting agent

Press `n` from any view to visit waiting or interrupted agents, longest wait first. This searches all sessions, including agents under wrapper shells, regardless of Tree or Agents filters. If none need input, `n` visits settled agents with unread notifications, oldest first. With no targets, it does nothing.

Repeated presses cycle through the list. A subagent's wait starts when it asks. Ties follow tree order, and linked windows appear once per session. Stale reports drop out after 15 minutes.

#### Managing integrations

Run these examples from the repository root, or add it to `PATH` and omit `./`.

| Command | Purpose |
|---|---|
| `./canopy integration status` | List executables, configuration paths, and installation states |
| `./canopy integration install gemini --dry-run` | Preview changes |
| `./canopy integration install codex claude` | Install specific integrations without prompts |
| `./canopy integration uninstall codex` | Remove an integration |
| `./canopy --version` | Get the version for a bug report |

The version comes from the newest release in `CHANGELOG.md`, with `+unreleased` for newer entries or `unknown` if the file is missing. To keep hook paths stable across installs, set `TMUX_CANOPY_INSTALL_ROOT` to an absolute directory or symlink containing `scripts/agent-hook`.

The installer merges its own command hooks into existing Codex, Claude, Gemini, and Cursor (`~/.cursor/hooks.json`) JSON, preserving unrelated settings and hooks. Antigravity uses a named Canopy entry in `~/.gemini/config/hooks.json`; installing or uninstalling it also removes Canopy's older entries from `~/.gemini/antigravity-cli/settings.json`. It installs dedicated Pi, Oh My Pi, and OpenCode extension/plugin files. Existing files with different content are left untouched. Repeating an install is safe; uninstall removes only Canopy's matching hook commands or unmodified dedicated files. Before changing an existing JSON file, Canopy writes a timestamped `.canopy-backup-*` copy and replaces the file atomically. JSON formatting may be normalized. Invalid JSON is left untouched; use the manual examples below in that case. Restart or reload the affected agent after installing or uninstalling its integration, and use Codex `/hooks` to review and trust its hook definition.

For manual setup, merge [claude-hooks.example.json](claude-hooks.example.json) into your existing `~/.claude/settings.json` (or `$CLAUDE_CONFIG_DIR/settings.json`). For Gemini CLI, merge [gemini-hooks.example.json](gemini-hooks.example.json) into `~/.gemini/settings.json`. For Cursor Agent, merge [cursor-agent-hooks.example.json](cursor-agent-hooks.example.json) into `~/.cursor/hooks.json` (flat list-of-`command` objects per event). Canopy does not register shell or tool permission hooks for Cursor; lifecycle reports omit verified **needs-input**. Cursor treats `subagentStart` as a permission hook, so Canopy's reporter answers fail-open `{"permission":"allow"}` for that event only so observation does not block Task subagents. Hook coverage in the `agent` CLI is still partial and version-dependent - panes may stay `[process]` until a supported event arrives. Restart `agent` inside tmux after install or uninstall because hooks load at process start. For Antigravity (`agy`), add the named entry in [agy-hooks.example.json](agy-hooks.example.json) to `~/.gemini/config/hooks.json`; remove any older Canopy `agy` commands from `~/.gemini/antigravity-cli/settings.json`. Replace the example absolute path in each file and keep other hook entries. These adapters require Python 3 and a supported agent running inside tmux. See the official [Claude Code hooks](https://code.claude.com/docs/en/hooks), [Gemini CLI hooks](https://geminicli.com/docs/hooks/reference/), and [Antigravity hooks](https://www.antigravity.google/docs/hooks/) contracts.

#### OpenCode

OpenCode uses a plugin rather than a shell hook. `canopy integration install opencode` writes `~/.config/opencode/plugins/canopy-agent-state.js` and sets `"type": "module"` in `~/.config/opencode/package.json`. If the installer flags an older copy as modified, review it and move it outside the plugins directory before installing. Check `/plugins` in OpenCode 2; use `/reload` if needed. The shared service can report without `TMUX_PANE`: Canopy matches the session directory to one live OpenCode pane and verifies the process identity on later events. Ambiguous matches are ignored. Without `TMUX` the service reaches only tmux's default server.

The [OpenCode adapter](opencode-canopy.plugin.js) uses `server()` hooks on OpenCode 1.18.29+ and a `setup()` event subscription on OpenCode 2. It reports session creation, renames and deletion, execution progress and outcomes, tools, permissions, and questions (forms in OpenCode 2). Replies clear only the matching request ID. It never changes a permission decision, blocks a tool, or rewrites a prompt.

#### Antigravity, Pi, and Oh My Pi

Antigravity's documented hooks support Canopy's observational `PreInvocation`, `PostInvocation`, `PostToolUse`, and `Stop` reports. Invocation hooks keep a long-running turn's report fresh between tool calls. A fully idle stop appears as **turn ended**; a stop with background work still active remains **working**; a stop with an error appears as **interrupted**. Antigravity subagents spawned via `invoke_subagent` appear as child lines with their role and working status; subagent conversation IDs are resolved from session metadata. Terminating subagents via `manage_subagents` removes them immediately, and fully idle stops transition active subagents to completed before they are pruned on the next prompt. The hook contract has no dedicated permission-request event, so Canopy does not show verified Antigravity needs-input rows. Canopy never registers `PreToolUse` or sends an allow/deny tool decision. Reinstall an earlier Antigravity integration with `canopy integration install agy`, then restart `agy` and check `/hooks`.

For Pi, copy [pi-canopy.extension.ts](pi-canopy.extension.ts) into `~/.pi/agent/extensions/`, set its reporter path, and reload Pi (`canopy integration install pi` writes that file). For Oh My Pi, put a separate copy in its extension directory and set `kind` to `omp`. The extension reports session start, agent start, tool execution (to keep a long turn fresh), extension UI prompts as **needs input**, an aborted or errored settle as **interrupted**, agent end / settled as **turn ended**, and shutdown. It never blocks a tool or answers a prompt. Built-in tool confirmations that do not emit `ui_prompt_start` stay unverified.

#### GitHub Copilot CLI and Grok Build

GitHub Copilot CLI and Grok Build load every hook file in a directory, so `canopy integration install copilot` writes `~/.copilot/hooks/canopy.json` and `canopy integration install grok` writes `~/.grok/hooks/canopy.json` (or `$GROK_HOME/hooks/canopy.json`), next to any hook files of your own. Canopy owns those files outright: uninstalling deletes them, and a file you have edited is left alone and reported as modified. Restart the agent inside tmux afterward. Copilot reports session start, prompts, tool completion, `notification` events of type `permission_prompt` or `elicitation_dialog` as **needs input**, `agentStop` as **turn ended**, an unrecoverable `errorOccurred` as **interrupted**, and session end; its hook payload carries no event name, so each hook passes it as an argument. Grok reports the same states from its Claude-style events, plus `StopFailure` and `StopCancelled` as **interrupted**. Grok events from a subagent's own session (`subagentType`) are ignored, a report for an older turn (`promptId`) cannot overwrite the current one, and the observe-only `Stop` Grok sends while a session closes is not a turn end. Neither adapter shows subagent lines yet. Grok also runs the hooks in `~/.claude/settings.json` and `~/.cursor/hooks.json` by default; Canopy's Claude and Cursor reporters ignore those events in a Grok pane, because each report must come from its own agent's process.

Claude Code and Grok send `Stop` when a turn ends even if a `run_in_background` shell or a background subagent is still running. Canopy keeps such an agent **working** while the event lists any background task as running, and shows **turn ended** on the later `Stop` that has none. Older Claude Code versions without the field still show **turn ended** at the first `Stop`.

#### Process-only detection

Canopy can detect an agent under a wrapper such as `bwrap`, `firejail`, `sandbox-exec`, `nono`, or `fence`. If the sandbox clears the environment or hides the tmux socket, lifecycle reports can't reach tmux and the agent stays at `[process]`.

Crush (Charm's `crush`) is detected by its process only: it appears in the Agents view, the footer, and the drawer as `[process]`, without a verified state. Its released hook support covers only `PreToolUse`, which cannot report a finished turn or a request for input, so Canopy has no Crush adapter yet. Crush can ring the terminal bell when it needs permission or finishes (its `notifications` setting); with `bell` in `@tmux-canopy-notifications`, Canopy then marks that pane with its bell badge.

Hermes Agent (NousResearch's `hermes`) is also detected by its process only, for now. Its installer puts a shell launcher named `hermes` on your `PATH` that runs Hermes' bundled Python (`python3 -I -c …`, importing `hermes_cli`), and its TUI runs as `python3 -m tui_gateway`, so no process is named `hermes`. Canopy recognizes a Python process as Hermes when its arguments import `hermes_cli`, run the `tui_gateway` module, or run a script named `hermes` or `hermes-agent`; any other Python process stays Python. The pane shows Hermes' `☿` icon and appears in the Agents view, the footer, and the drawer as `[process]`.

#### Hooks without a pane

Hooks normally inherit `TMUX_PANE`. If it's missing, Canopy looks for a pane whose root process is an ancestor of the agent. Without `TMUX`, it queries the default tmux server.

For a Claude Code background session outside tmux, Canopy looks for a client running `claude attach <id>` or `claude --resume <id>` in a pane. An attach ID can be a prefix. Exactly one pane must match: if two clients show the same session, neither receives the report. Canopy verifies the client process in the matching pane.

### Alerts

Alerts tell you when an agent needs you, or when a pane rings the bell or goes quiet, even when the sidebar is closed. They are off by default:

```tmux
set -g @tmux-canopy-alerts 'both'         # off, desktop, tmux, or both
set -g @tmux-canopy-alert-events 'agents' # agents, bell, silence, activity, or all
set -g @tmux-canopy-alert-sound 'default' # optional, desktop only
set -g @tmux-canopy-alert-detail 'brief'  # or full: include the agent's last reply
```

| Value | Delivery |
|---|---|
| `off` | Default. No alerts. |
| `desktop` | A desktop notification: `terminal-notifier`, then `osascript` (shown as Script Editor) on macOS; `notify-send` on Linux. If macOS refuses `terminal-notifier`, `osascript` is tried. Without a notifier, nothing is shown. |
| `tmux` | A five-second `display-message` on every attached client. |
| `both` | Both of the above. |

`@tmux-canopy-alert-events` is a comma-separated list of what alerts; unknown names are ignored, and `all` means every one:

| Event | Alerts when |
|---|---|
| `agents` | Default. An agent with a lifecycle adapter needs input, finishes, or is interrupted (below). |
| `bell` | A pane rings the terminal bell. Many tools do when they finish (`make; tput bel`, shell prompts that ring after long commands, Crush). tmux monitors the bell by default. |
| `silence` | A pane prints nothing for the window's `monitor-silence` seconds. Turn that on with `silence` in `@tmux-canopy-notifications` and `@tmux-canopy-silence-seconds`, or with tmux's own `monitor-silence`. |
| `activity` | A background window prints anything. Needs `monitor-activity`, which `activity` in `@tmux-canopy-notifications` turns on. Noisy for logs and spinners. |

Bell, silence, and activity alerts use tmux's own alert hooks, the same ones that put badges in the sidebar, and follow tmux's `bell-action`, `silence-action`, and `activity-action`. Choosing them in `alert-events` installs those hooks even when the sidebar shows no badges, but never turns on monitoring by itself. While the sidebar keeps a badge for the pane, its alert fires once until you read the pane, however many events arrive; without a badge, each event alerts. A tmux alert names the pane's command, the project, and the session and window:

```text
Bell from make · shop-api          sleep went quiet · shop-api
work:3 build                       work:3 build
Rang the bell                      No output for 30s
```

With `@tmux-canopy-alert-detail 'full'`, the body is the pane's last line of output instead (for silence, after `No output for 30s ·`). tmux attributes an alert to the window, so the pane named is that window's active pane.

An agent alert fires once when a pane's lifecycle report changes to **needs input** (an approval or question), when a turn ends after the agent was working or waiting (**finished**), or when such a turn is cut short by an error or an interrupt (**was interrupted**). Repeated reports of the same state stay quiet. Each alert has three lines:

```text
Claude Code needs input · shop-api       ← agent, event, and project (the pane's directory)
work:2 · Fix the flaky login test        ← session:window, and the pane's topic
Run the test suite: make test            ← the request and its command
```

The topic is the pane title that agents such as Claude Code set, without its leading spinner or status glyph; when the title is only the host name, the window name is shown instead. The body depends on the event: the request and its command for **needs input** (a subagent's request names the subagent), `Turn ended after 4m` for **finished**, and `Stopped after 1m` for **was interrupted**. The duration counts from when the agent last started working: its prompt, or the last approval. `notify-send` has no subtitle line, so the second line starts the body; the `tmux` message joins all three with `·`.

With `@tmux-canopy-alert-detail 'full'`, a finished Claude Code or Codex turn shows the start of the agent's last reply instead, on one line and cut to 150 characters: `All tests pass. The flaky test was a race in… (after 4m)`. The default, `brief`, leaves it out, because a reply can contain code or anything else from the conversation, and desktop notifications can appear on a locked screen and stay in the notification history. Text reaches the delivery script through its environment, not its command line, so other users on the machine cannot read it in `ps`.

No alert is sent while you are looking at the pane: when it is the active pane of the active window on an attached client. With `focus-events on`, that client's terminal must also have focus, so an agent in a visible pane still alerts while you work in another application. Without `focus-events`, tmux cannot tell, and a visible pane counts as seen. Canopy does not change `focus-events` or any other tmux option.

Clicking a `terminal-notifier` alert brings your terminal forward and moves tmux's most recently active client to the agent's pane, switching session and window as needed. The click runs as a short `/bin/sh` command that names the tmux binary and server socket directly, so it works without tmux in `PATH`; `terminal-notifier` runs it itself, and nothing waits for the click. The terminal brought forward is the application that started the tmux server (macOS's `__CFBundleIdentifier`). Clicking an alert for a pane that has since closed does nothing. `osascript` and `notify-send` alerts are display-only.

`@tmux-canopy-alert-sound` adds a sound to desktop alerts; it does not affect `tmux` messages. `off` (the default) is silent. `default` plays the usual notification sound: the system default with `terminal-notifier`, Glass with `osascript`, and the theme's `message-new-instant` with `notify-send`. Any other value is passed as a sound name: a macOS sound such as `Glass`, `Ping`, or `Submarine`, or a [freedesktop sound name](https://specifications.freedesktop.org/sound-naming-spec/latest/) on Linux, where support depends on the notification service. Values other than letters, digits, `.`, `_`, and `-` are ignored.

Agent alerts need a lifecycle adapter, since a `[process]`-only agent reports no state; a bell alert can stand in for one that rings the bell. The reporter reads the setting in a tmux call it already makes, so reports that do not alert cost nothing extra; an alert starts one short-lived script that the agent's hook does not wait for. Run `canopy alerts test` (optionally with `desktop`, `tmux`, or `both`) to send a sample. It says which notifier delivered it and which refused, and exits non-zero when none did. macOS asks each notifier for permission once: if `terminal-notifier` is refused, allow it under System Settings → Notifications (open its app once with `open` if it is not listed). `osascript` exits successfully even when macOS hides its notification, so check that one on screen. `canopy doctor` shows the setting and the notifiers found, in the order they are tried.

### Agent task names

When two agents share a checkout, open Agents (`4`), select a pane and press
`r` to give its task a short name. Or choose **Name agent task** (`a`, then
`T`) on a pane or window. On a window the action targets the active content
pane, or the first content pane when the dock has focus. `r` on a compact
window still renames the tmux window. Clear the field and press Enter to
remove the alias; Esc cancels.

Tree, Agents, the inspector and the agent list prefer your alias over the
reported title. `Ctrl-g` searches both names even when the row is folded or
the sidebar clips the label. A live, verified lifecycle report is required.
Process detection alone cannot identify a conversation.

Manual aliases are limited to 80 characters. They are shared across clients
on this tmux server, keyed by agent kind and session ID. Resuming the same
session restores the alias on its next report, even in another pane. A new
session ID gets its own name. Aliases last until cleared or the server exits.
Canopy does not rename the agent's own session or derive names from prompts.

OpenCode reports session titles and renames; Pi and Oh My Pi report a name
when their session manager provides one. Update older copies of these adapters
to receive the new fields. Other adapters can supply `session_name` (or
`thread_name` for Codex). If no title is available, manual aliases still work.

### Common reporter contract

External integrations can report normalized state without implementing an agent-specific Canopy adapter. Send one JSON object to `scripts/agent-report` from the supported agent's process context inside its tmux pane:

```json
{"agent":"pi","session_id":"session-123","session_name":"Fix layout","state":"needs-input","request":{"id":"request-9","tool":"shell","summary":"Confirm command","command":"make test"}}
```

`agent` must identify a supported live process (`claude`, `codex`, `opencode`, `gemini`, `pi`, `omp`, `agy` or `antigravity`, `cursor-agent`, `copilot`, `grok`, or `hermes`), and `session_id` must remain stable for that agent session. Send `ready` to begin or replace a session, then `working`, `needs-input`, `turn-ended`, `interrupted`, or `session-ended` as lifecycle events occur. A needs-input report must include a request ID, tool, or summary. The optional request object accepts `id`, `tool`, `summary`, and `command`; Canopy bounds and sanitizes these fields. Send a later lifecycle state to clear the pending request. Reports are accepted only when `TMUX_PANE` identifies a live pane containing the matching agent process. The endpoint is observational: it cannot approve, deny, or send input to an agent. Unknown agent kinds, malformed states, stale sessions, and unverified panes are ignored.

### Codex hook setup

Codex CLI can optionally report lifecycle events to the selected pane's agent drawer. `./canopy integration install codex` merges Canopy's hooks into `~/.codex/hooks.json`, or `$CODEX_HOME/hooks.json` when `CODEX_HOME` is set. It includes `SubagentStart` and `SubagentStop` so Codex children appear under their parent pane. For manual setup, copy [the example hook configuration](codex-hooks.example.json) there, replace every `/absolute/path/to/tmux-canopy` with your installation's absolute path, and merge its `hooks` object with any hooks you already use. Python 3 is required for this optional script. Codex enables hooks by default; if your `config.toml` explicitly has `[features] hooks = false`, change it to `true`. Restart Codex inside tmux, then use `/hooks` to review and trust the new definition. See [OpenAI's hook documentation](https://learn.chatgpt.com/docs/hooks) for the event contract and trust flow.

With exchange excerpts disabled, the reporter stores bounded status, tool name, optional approval description and command, session/turn identity, pane PID, Codex process PID/start time, and update time in tmux pane options. It never approves, denies, sends input, or changes agent permissions. A `PermissionRequest` appears as **Approval requested (hook report)**: the event does not prove a person must respond, because another reviewer may approve automatically. A matching `PreToolUse` clears it if Codex delivers that event after approval; otherwise a matching `PostToolUse` clears it when the tool finishes. A new prompt, turn end, interruption, or session end also clears it. Matching ignores the optional human approval description, which may be absent from later tool events. After 15 minutes without a fresh report, the sidebar clears the status and origin marker; the inspector shows **Stale report** and the last report age, without the old request or command. If the pane or Codex process changes, the report is ignored. `Stop` means **Turn ended**, not task finished. Claude Code and Codex without hooks continue to show the unverified screen summary.

Codex 0.159 and later run hooks in a shared `codex app-server` daemon (`features.daemon_auto_start`, on by default) instead of in the Codex process in your pane. The daemon keeps the environment of whichever pane started it, so its hooks all name that pane in `TMUX_PANE`. Canopy recognizes a hook running under the daemon and routes it by session instead: to the pane already following that session, or, when a session starts, to the only Codex pane whose directory matches the session's `cwd`, preferring one not yet following a session. If two Codex panes share that directory and neither is following the session, Canopy reports nothing rather than guess, and those panes show `[process]`; give them different directories, or run `codex --no-daemon`, to get their status. A daemon started outside tmux has no tmux server to report to.

Tree and Agents rows use compact state marks in the default quiet appearance. Folders and classic rows show status words such as `WORKING` or `NEEDS INPUT`, with a dim origin marker; finished/unknown states recede visually. In the Agents view, `[process]` means executable detection only. Labels require matching pane and process identities plus a recent hook report; screen hints never become row status. Hook events refresh rows without switching views; a bounded expiry worker refreshes when a report becomes stale. tmux 3.8 and later also monitor pane command changes once per second; tmux 3.7c refreshes on focus changes and Ctrl-r. The drawer shows the report source, request details when available, and unverified screen hints otherwise. On Linux, the Agents view uses an optional Python 3 `/proc` scan; it falls back to `ps` when Python or `/proc` is unavailable.

Previews are on-demand snapshots, not continuously polled terminals. Neither preview mode resizes the real application, moves panes, or replaces the sidebar's fzf process. Reopen an already-running sidebar after upgrading to pick up the new no-wrap setting and `Shift-p` binding.

### Content layouts

`prefix + Space` (`Ctrl-b Space` with the default prefix) cycles content-only layouts: even-horizontal, even-vertical, main-horizontal, main-vertical, tiled, and the two mirrored main layouts. The sidebar's width, full height, and configured left/right edge stay fixed. The sidebar's **Layouts** action menu uses the same mechanism. With one content pane, there is nothing to rearrange; without a sidebar/slot, ordinary native layout commands are used.

The implementation generates one checksummed native layout for the existing panes and applies it directly-no temporary windows, pane recreation, or whole-window layout followed by a repair. Stable placeholder slots are protected too. Layouts that cannot fit are skipped during cycling or refused for explicit selection. Zoomed windows are left alone; unzoom before cycling. Multiple docks or a dock already reordered by other commands are refused rather than risking an application's position; reopen a displaced sidebar to restore normal ordering.

This protection covers `prefix + Space` and the sidebar layout menu. Direct native `select-layout`, the native Meta-number preset bindings, and `rotate-window` still operate on the whole window.

### Icons

Application icons keep a fixed column and stay dim by default so names and structure dominate. Full command-aware color is used for the active content pane and for detected agents: blue editors, Kubernetes tools, and Gemini, yellow Node/Python, Claude, Oh My Pi, and Hermes, red Git/npm/OpenShift, cyan SSH/Codex/Antigravity/system monitors, magenta Pi and Crush, and neutral OpenCode and Cursor Agent. Oh My Pi uses the same π mark as its [icon](https://github.com/can1357/oh-my-pi/blob/main/assets/icon.svg); the orange plug on that mark cannot be drawn in one terminal cell, so the row uses yellow instead of Pi's magenta. In Unicode and Nerd Font themes, shells show a prompt glyph (`❯`, or a terminal icon with Nerd Fonts) and unknown commands show their names without a default icon; ASCII retains its plain pane marker. The green active-location dot remains separate from the accent bar on the selected row. Tree guides, paths, inactive tabs, and metadata are dimmed; yellow marks notifications and delete/dead-pane warnings. The gutter is blank, so that bar does not repeat down the list, and scrollbars use a thin, dim line. These styles apply to Nerd Font, Unicode, and ASCII glyph themes; `theme=mono` disables source styling and uses fzf’s monochrome interface.

Icon themes:

| Theme | Behavior |
|---|---|
| `nerdfont` | Nerd Font glyphs for recognized apps; requires a Nerd Font in the displaying terminal |
| `unicode` | Command-aware Unicode symbols with no Nerd Font dependency |
| `ascii` | Plain ASCII markers |
| `auto` | Use Unicode (the default); font availability cannot be inferred from the tmux server |

Folder and application icons follow the selected appearance. Explicitly configured
icons remain available in either mode.
Recognized pane commands retain app glyphs and shells show a prompt chevron (`❯`), while unknown commands leave that slot blank so names stay aligned. The Unicode theme uses compact symbols such as `✎` for editors, `◇` for Git, `✳` for Claude, and `❋` for Codex. The Nerd Font theme uses Codicons for Claude (`cod-claude`), Codex (`cod-openai`), Cursor (`cod-cursor`), and Gemini's four-point star; these need a current Nerd Font. OpenCode's logo is a pixel wordmark, so its row uses a code glyph instead. Antigravity keeps an orbit glyph. Pi and Oh My Pi use `π`. Set `@tmux-canopy-icon-session`, `@tmux-canopy-icon-window`, or `@tmux-canopy-icon-pane` to override the corresponding structural icon.

Override a recognized app's icon with `@tmux-canopy-icon-<app>`; set it to `none` to leave its icon slot blank. These options work with every icon theme and take effect after `Ctrl-r` in the sidebar. For example:

```tmux
set -g @tmux-canopy-icon-claude '✦'
set -g @tmux-canopy-icon-codex 'none'
```

| Option suffix | Commands covered |
|---|---|
| `nvim`, `vim` | `nvim`; `vim`, `vi` |
| `shell` | `bash`, `zsh`, `fish`, `sh` |
| `node`, `python` | `node`, `npm`, `npx`; `python`, `python3` |
| `git`, `ssh`, `kubectl` | `git`, `lazygit`, `hunk`; `ssh`; `kubectl`, `oc`, `k9s` |
| `claude`, `codex`, `gemini` | `claude`, `claude-code`; `codex`; `gemini` |
| `pi`, `omp`, `opencode` | Each matching command |
| `agent` | `agent` (Cursor Agent CLI; Agents view labels the kind `cursor-agent`) |
| `antigravity` | `agy`, `antigravity` |
| `crush` | `crush` (Charm's Crush) |
| `copilot`, `grok` | `copilot` (GitHub Copilot CLI); `grok` (Grok Build) |
| `hermes` | Hermes Agent, including its Python launcher (`☿` by default in every theme; Nerd Fonts has no Hermes glyph) |
| `make`, `top` | `make`, `cmake`, `ninja`; `top`, `htop`, `btop` |

The existing `@tmux-canopy-icon-pane` controls the fallback for unrecognized commands. App override values are scrubbed of control bytes before rendering; keep them to one terminal glyph for alignment.

For Nerd Font icons, install and select a recent Nerd Font or Symbols Nerd Font on the computer displaying the terminal. A font found on the tmux server does not establish that a local or remote terminal can render it. If a symbol appears as a question mark, select the `unicode` or `ascii` theme, or update the terminal font and keep `nerdfont` explicitly selected. Reload the tmux configuration after changing the theme.

Generic activity can be noisy for log tails. Use `bell`, `activity,bell`, or `none` according to the desired signal level. Use `notification-target status` to return alert presentation to the normal tmux status bar without collecting sidebar unread state. Silence monitoring is only enabled when `silence` or `all` is configured.

When smooth navigation is enabled, the plugin wraps `prefix + n`, `prefix + p`, `prefix + 0` through `prefix + 9`, and the configurable last-window key (`prefix + Tab` by default). It resolves the destination, moves the sidebar, updates ownership state, and selects the destination in one tmux command queue. The same transition handles the status line: a click on a window tab (`MouseDown1Status`) and the wheel over it (`WheelUpStatus`, `WheelDownStatus`), so the sidebar does not blink in after the new window appears. Canopy replaces these three only while they are tmux's own defaults; a binding of yours is left alone, and a click that is not on a window tab keeps tmux's default action. The fallback hooks still handle `choose-tree`, external `select-window` calls, session changes, and any status-line binding of yours. Set smooth navigation to `off` to restore the previous bindings, or set the last-window key to `off` to restore only that binding. Changing the toggle key also restores its previous binding. Reloads preserve user changes made after Canopy installed its bindings. Notification monitors are restored when their providers are disabled. Ownership restoration applies to bindings/settings first installed by this version; settings overwritten by older versions cannot be reconstructed, so start a fresh tmux server when upgrading those installations.

## Architecture

| Component | Responsibility |
|---|---|
| `tmux-canopy.tmux` | Configuration, toggle binding, and window/session hooks |
| `canopy` | CLI for interactive setup, agent integration management, diagnostics, detail toggles, and alert testing |
| `scripts/config-lib.sh` | Batched state loading, key/option ownership records, and command queueing |
| `scripts/theme-lib.sh` | Resolve `ansi` inherited tmux colors, built-in theme presets, `fixed`, `mono`, and `@tmux-canopy-color-*` overrides |
| `scripts/path-lib.sh` | Home-directory path shortening (`~/…`) |
| `scripts/git-lib.sh` | Lock-free Git root discovery, branch lookup, and worktree dirty summary |
| `scripts/toggle` | Create or close the invoking client's sidebar |
| `scripts/follow` | Move an existing sidebar pane to the client's selected or newly created window |
| `scripts/navigate` | Dispatch next/previous/last/numeric window navigation |
| `scripts/navigation.sh` | Shared batched navigation, fast paths, and guarded layout/selection transactions |
| `scripts/sync-width` | Debounce legacy live-mode resizes and synchronize inactive slots |
| `scripts/resize` | Commit one-shot and preset widths to the sidebar and slots |
| `scripts/mouse-resize` | Detect sidebar-border drags and commit on mouse release |
| `scripts/edge-refresh` | Debounced reload after sidebar resize so right-edge marks realign |
| `scripts/refresh-sidebar` | Remember the live content target and publish owner-only active-location updates, at once and then debounced |
| `scripts/responsive-width` | Re-clamp fixed/percentage widths after terminal resizing |
| `scripts/cleanup` | Repair stale ownership/targets and remove orphan slots |
| `scripts/reap-empty` | Finish content-empty windows while preserving the dock and native successor selection |
| `scripts/balance-window` | Restore sidebar width and resize remaining content pane when multiple panes are closed down to one |
| `scripts/restore-window-layout` | Scale and restore saved content-pane layout geometry when closing a dock or slot |
| `lib/scale-layout.awk` | Scale tmux layout strings to new window dimensions and recompute layout checksums; reads both the checksummed layout string of tmux 3.7c and the JSON layout tmux 3.8 reports, and writes the checksummed form both accept |
| `scripts/notify` | Validate/deduplicate events, batch unread clears, and coalesce refresh workers |
| `scripts/notification-lib.sh` | Native hook predicates and expiring clear claims |
| `scripts/details` | Toggle or set Git branch and directory detail visibility at runtime (`canopy-branch` / `canopy-directory`) |
| `scripts/ssh-lib.sh` | Cached SSH destination and remote title-path resolution for active SSH client panes |
| `scripts/directory-prompt.sh` | Opt-in Bash `PROMPT_COMMAND` notifier for directory changes |
| `scripts/directory-refresh` | Debounced sidebar refresh helper for directory changes |
| `scripts/tree-filter` | Tree filter menu, literal text prompts, and per-sidebar overrides |
| `scripts/quick-switch` | Global `Ctrl-g` fzf switcher across all sessions, windows, and panes |
| `scripts/jump-current` | Return selection pointer to the current content pane or visible parent (`Ctrl-o`) |
| `scripts/jump-agent` | Jump to the longest-waiting or oldest unread completed agent across all sessions (`n`) |
| `scripts/view-header` | Render the current-view title and row count for Processes and Buffers, quiet's contextual footer, and operation mode state |
| `scripts/sidebar-source` | Publish complete in-memory view snapshots or a recoverable error row |
| `scripts/state-lib.sh` | Atomic reads and writes for the sidebar's private state file |
| `scripts/launch-lib.sh` | Shell/tmux quoting, native prompts, detached action jobs, preflight checks, and bounded owner-targeted failures |
| `scripts/ui-options.sh` | Shared preflight and runtime fzf options/bindings |
| `scripts/doctor` | CLI and contextual-popup diagnostics |
| `scripts/sidebar-action` | Dispatch view-specific focus, buffer, process, and action-menu operations |
| `scripts/preview-mode` | Cycle docked preview drawer mode (`Terminal preview`, `Agent inspector`, `Agent list`, and conditional `SSH list`) |
| `scripts/sidebar-preview` | Dispatch and row-budget object, process, pane, and buffer previews |
| `scripts/agent-preview` (`scripts/codex-preview`) | Render the Agent inspector card and Agent list drawer |
| `scripts/ssh-preview` | Render the host-grouped SSH list drawer across all sessions |
| `scripts/pane-preview` | Capture recent shell rows or the active TUI screen without resizing |
| `scripts/preview-popup` | Open an owner-targeted enlarged read-only snapshot |
| `scripts/content-layout` | Cycle/apply content-only layouts with native fallback |
| `lib/content-layout.awk` | Generate checksummed layouts with a fixed full-height dock |
| `scripts/process-source` | Index one process snapshot and render descendants for all content panes |
| `scripts/buffer-source` | List native tmux buffers |
| `scripts/buffer-lib.sh` | Buffer identity tokens and system-clipboard command detection |
| `scripts/info` | Render session/window/pane metadata in a native popup |
| `scripts/sidebar` | Own the long-running fzf process and its temporary state |
| `scripts/tree-source` | Collect one batched, sanitized metadata snapshot |
| `lib/apps.tsv` | Shared app/agent registry: aliases, icon keys, labels, kinds, glyphs, colors, and hosted packages |
| `lib/apps-lib.sh` | Load the app/agent registry into shell arrays |
| `lib/tree-render.awk` | Render hierarchy, badges, state and occurrence-aware row identities |
| `scripts/tree-action` | Navigate, create, rename, delete, move, and manage selected objects |
| `scripts/tree-preview` | Render metadata and captured pane output |
| `scripts/help` | Display responsive, scrollable Help and Legend in an overlay or the current pane |
| `scripts/agent-hook`, `scripts/codex-hook`, `scripts/agent-report` | Shell entrypoints for lifecycle adapters and the common reporter contract |
| `lib/agent-hook.py`, `lib/codex-hook.py` | Lifecycle event normalizers and reporters (including Codex `app-server` routing) |
| `lib/agent_reporting.py` | Shared pane-option storage, process identity checks, per-pane locking, and alert triggers |
| `lib/agent_kinds.py` | Load the shared app/agent registry for Python, plus carrier-process rules and hosted Node/Bun/Python/Hermes argv resolution |
| `lib/subagent_state.py` | Parse, update, and format per-pane subagent records |
| `lib/agent-process.sh`, `lib/agent-process.py` | Portable `ps` and Linux `/proc` agent process tree detection |
| `scripts/agent-refresh`, `scripts/agent-expiry` | Debounced agent-event refresh and 15-minute stale-report expiry workers |
| `scripts/agent-animate`, `scripts/animate-frame`, `lib/animate.py` | Short-lived `WORKING` highlight animator and precomputed frame server |
| `scripts/alert` | Desktop (`terminal-notifier`, `osascript`, `notify-send`) and `tmux` alert delivery |
| `scripts/lib.sh` | Shared sidebar ownership and pane helpers |

Canopy's tmux hooks sit at array indexes it owns, 9000 to 9099 (`after-select-window[9001]` and so on), and its command aliases at 9100 to 9199. Every plugin load first removes whatever is at those indexes, then adds what the current settings need, so a hook a setting no longer needs never outlives it and entries left by an older version are cleared. Hooks and aliases of your own at other indexes are never touched; avoid those two ranges for them.

Stable tmux IDs (`$session`, `@window`, and `%pane`) are used internally. Display names are presentation only and can be renamed without invalidating the selected object.

## Development

Run syntax checks and the isolated tmux integration suite:

```bash
bash tests/run.sh
```

The process suite uses synthetic snapshots without a tmux server. It checks descendant and sibling order, pane attribution, linked-pane deduplication, deep trees and cycles, provider failures, and stable newline/NUL records. It also verifies that 50 panes and 10,000 processes use one process query and one graph renderer.

The integration suite starts a private tmux server and verifies:

- full-height placement on either edge, with left as the default
- configured width
- pane identity preservation while following windows
- client-scoped ownership and toggling
- notification destination and manual clearing
- native rename and confirmed deletion
- window reorder and link/unlink occurrence behavior
- pane zoom/swap/layout/synchronization and dead-pane respawn
- process and buffer source dispatch
- dynamic view headers and ANSI-styled tree rendering
- orphan cache and slot cleanup
- percentage/min/max width behavior
- staged mouse commits, preset cycling, and live-mode compatibility
- zoom refusal and unzoom restoration

The width suite reproduces stale 510-column hidden windows with a 211-column attached client and `aggressive-resize on`. It checks native/scripted and cross-session switches, committed widths, narrow-window clamping, terminal shrink/grow, transition guards, percentage widths, numeric format boundaries, and persistent sidebar/fzf process identity.

The additional navigation suite requires Python 3 for its test harness only (not for the sidebar). It starts tmux with `-f /dev/null`, attaches real PTY clients, runs the actual fzf sidebar, and verifies no-op and same-window command counts, next/previous/last navigation, cross-session and linked-window targets, stale hook targets, client-specific relative navigation, native new-window following, window-local scope, navigation with the sidebar closed, fzf PID preservation, and zero application `SIGWINCH` signals during warmed slot switches.

The rendering suite additionally verifies snapshot field safety, linked-row uniqueness, collapse state, real fzf tracking through rename/notification/filter reloads, session-correct linked-pane activation, deleted-selection fallback, notification source validation, a 20-event concurrent burst producing one refresh, one quiet clear per guarded navigation, and expired-worker recovery.

The focus suite uses real client keystrokes and SGR mouse clicks to check live pane/window/session markers, remembered content on sidebar focus, pointer following on native pane and window switches and pointer return on same-pane departure, clearing a search when jumping to the active pane, collapsed branches, rapid pane-switch coalescing, stale hook targets, new windows, linked-session occurrences, and rejection of refresh requests from a non-owning client. The stability suite captures the real sidebar terminal stream to detect pre-reload erases, holds a background snapshot to verify newer refreshes win, checks header replacement through empty views and failure/recovery, checks selected-command contrast on light/dark black-and-white palettes, and exercises navigator routing and search backspace on both edges.

The preview suite checks row budgets, real fzf no-wrap rendering with ANSI/Unicode, the `p` toggle, fixed drawer height, alternate-screen capture, popup safety, and zero application resize signals from previews. It also exercises actual `prefix + Space` keystrokes against the persistent sidebar. The layout suite covers all presets, reverse cycling, focus/ID preservation, slots, single content panes, zoom refusal, native fallback, and insufficient space.

The multiline suite checks NUL framing and legacy compatibility, one identity per two-line pane, aligned/subdued paths, no spacer rows, real second-line mouse selection, one-object keyboard movement, path filtering, reload/density-change tracking, and Enter targeting a non-first content pane.

The launch suite copies the project to a path containing spaces, quotes, dollar signs, commas, parentheses and literal tmux-format text. It tests missing/incompatible fzf, damaged installations and unusable TMPDIR without geometry/zoom changes; Bash/zsh/fish default shells when installed; hostile ambient fzf defaults; real provider failure/recovery with preserved fzf/query; empty-view switching; diagnostics menus; native hooks/toggle bindings; runtime fzf failures; owner-only failure delivery; and literal buffer names/rename responses, including tmux command/format-job injection attempts. Test-only wrappers inject probe bindings; production does not accept ambient fzf bindings.

The lifecycle suite exercises real shell exit and Ctrl-D, native pane killing and confirmed last-pane deletion, retained-dead panes, background slot-only windows, warm multi-pane destinations, linked-window closure, session fallback/detachment, unrelated client detachment, and sidebar/fzf PID preservation in global/window scope and slot/move modes. Final-session detachment must not send resize signals to an unrelated application.

The filter suite checks linked/current-session scope, unread aggregation, literal
text matching, configuration overrides, empty results, compact eligibility, narrow
headers, native menus/prompts, and matching-descendant navigation.

The quick-switch suite exercises the actual popup with collapsed branches, compact
rows, linked-session targets, pending operations, cancellation, and deleted targets.
It verifies that sidebar state and the running fzf process survive navigation.

The buffer suite checks encoded identities, preview/paste/delete targeting, Unicode and separator-bearing names. The configuration suite checks binding/monitor restoration and later user overrides.

Additional suites in `tests/run.sh` cover hook gating (`hook_gating`), the tmux 3.8 pane-command monitor (`monitor_hook`, which skips where `set-hook -B` does not exist), CLI setup and integration installation (`setup`), Git branch and dirty context (`git_context`), `quiet` appearance and layout (`quiet`, `quiet_layout`), place labels (`labels`), runtime detail toggles (`details`), view headers and footers (`view_headers`, `footer`), icon themes and alignment (`icons`, `icon_alignment`), notifications and attention rollups (`notifications`, `attention`), global agent jump (`jump_agent`), desktop and tmux alerts (`alerts`), subagent tracking and Codex `app-server` routing (`subagents`, `codex_subagents`, `codex_daemon`), pane-less hook attribution (`agent_no_pane`), agent actions (`agent_actions`), orphan process and report cleanup (`orphans`), lifecycle reporters and process detection (`agent_reporting`, `agent_detection`, `codex_panel`, `harnesses`), Help and Legend overlays (`help`), layout scaling (`layout_scaling`), native prompt responses on a sidebar pane whose id collides with tmux's response placeholder (`prompt_targets`), directory grouping and refresh (`directories`, `create_refresh`, `directory_refresh`), automatic session naming (`session_names`), themes and presets (`theme`), working-badge animation (`animate`), mouse wheel and resize behavior (`mouse`), wide CJK/emoji truncation (`wide_text`), and popup display mode (`popup`).

None of these suites alters the developer's active tmux server.

## Limitations

- tmux pane geometry is column-based rather than animated. Staged mode on the left eliminates intermediate application redraws, with the border jumping to its final position on release. Right-side mouse dragging uses native live resizing; the final width is saved on release.
- `move` transition mode changes layouts on every switch. `slot` mode incurs one initial resize when a window first receives a placeholder and one final resize when placeholders are removed.
- Generic `activity` notifications intentionally treat any output as attention; continuous log windows may be noisy.
- One dock owner is admitted per tmux server; independently owned popups are available to other clients. This prevents competing Canopy docks from changing each other's geometry, not native tmux clients from resizing shared windows. Detached-client cleanup uses the actual hook client; a sidebar whose terminal is no longer attached closes when another terminal attaches if the original detach was missed.
- Closing the sidebar returns its space to adjacent panes, but tmux may not reproduce every prior pane proportion exactly.
- Directory-only changes need Ctrl-r unless the opt-in Bash prompt notifier is enabled (`@tmux-canopy-directory-refresh` and `scripts/directory-prompt.sh`). There is no polling. See Directory-change refresh above.
- The hierarchy refreshes after navigation rather than subscribing to tmux control-mode events.
- Tree expansion is session/window based; panes are leaves.
- Multi-selection, bulk movement, and undo are not implemented.
- Desktop alerts appear on the machine running tmux; over SSH, only the `tmux` alert mode reaches you. Only `terminal-notifier` alerts on macOS can be clicked through to the pane.
- Deletion is intentionally irreversible after the second `x`; there is no trash or undo layer.
- New sessions created with `S` take the git repository's directory name when the selected pane is inside a repository (`my.project` becomes `my-project`; `.` and `:` are not allowed in a tmux session name). If that name is already in use, or the directory is not a repository, `S` uses the first available automatic name (`session-1`, `session-2`, and so on), which is styled dimmed. Press `N` to create a session with an immediate name prompt, or rename any session afterward with `r`.

## License

Licensed under the [Apache License, Version 2.0](../LICENSE).
