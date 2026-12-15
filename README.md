# tmux-canopy

[![Release](https://img.shields.io/github/v/release/jonmosco/tmux-canopy?sort=semver)](https://github.com/jonmosco/tmux-canopy/releases/latest) [![Test](https://github.com/jonmosco/tmux-canopy/actions/workflows/test.yml/badge.svg)](https://github.com/jonmosco/tmux-canopy/actions/workflows/test.yml)

**A native sidebar for your tmux workspace, with optional AI agent monitoring.**

Canopy puts every session, window, and pane of the tmux workspace you already have into one persistent, foldable sidebar (or an on-demand popup). Search with `/` or jump anywhere with `Ctrl-g`, preview panes live, split and move windows or panes across sessions, and manage pane-attributed processes (`2`) or paste buffers (`3`). As you switch windows and sessions, the docked sidebar follows you cleanly while preserving your selection, folded branches, and content-pane geometry.

Canopy runs on tmux hooks with Bash, `awk`, and `fzf`, with no daemon or compiled binary. It watches the agents you start yourself and never launches or manages them.

Press `A` to detect running coding agents. With optional lifecycle adapters installed through `canopy setup`, press `n` to jump to the longest-waiting agent, inspect its request with `i`, or send a reply with `>` without leaving your current pane.

## Preview

[![Canopy tour: dock the sidebar beside Neovim, walk a four-session tree with j and k, jump between windows with Enter or by clicking the status-line tabs while the tree follows, fold branches, and turn agent mode on and off with A](docs/assets/canopy-tour.gif?v=13)](docs/assets/canopy-tour.gif?v=13)

<details>
<summary><strong>Agent workflow (questions, inline reply, and jumping to a waiting agent)</strong></summary>

[![Canopy demo: three agents working across tmux sessions while you stay in Neovim, inspect a question and git diff with i, reply inline with >, and jump to a waiting agent with n](docs/assets/canopy-demo.gif?v=11)](docs/assets/canopy-demo.gif?v=11)
</details>

<details>
<summary><strong>Full UI walkthrough (folding, <code>/</code> search, <code>4</code> Agents view, and popup mode)</strong></summary>

[![Canopy walkthrough: browse and fold sessions, filter with search, preview panes, switch to Agents view, jump to a waiting agent, and open Canopy in popup mode](docs/assets/canopy-walkthrough.gif?v=11)](docs/assets/canopy-walkthrough.gif?v=11)
</details>

## Why Canopy?

- **A real native tmux dock that follows you:** Stays docked on the left or right edge across window and session switches (`prefix + n`/`p`/`0`–`9`/`Tab`, or clicking and scrolling the status line) using geometry-stable slot transitions so your editor doesn't resize-jitter. Switch to `popup` or `auto` mode whenever screen space is tight.
- **Full workspace control, not just a tree viewer:** Create context-relative splits (`s`/`v`), windows (`t`), and repo-named sessions (`S`) that inherit the selected pane's working directory. Rename (`r`), zoom (`z`), break panes (`b`), or move and link windows and panes across sessions with a two-stage mark-and-place (`m`). Cycle content-only layouts (`prefix + Space`) without shuffling the sidebar.
- **Processes, buffers, and unread rollups:** Switch from the **Tree (`1`)** to pane-attributed **Processes (`2`)** or tmux **Buffers (`3`)** with live preview and clipboard yank. Native activity, bell, and silence notifications roll up onto folded windows and sessions and clear when you focus the window.
- **Effortless AI agent awareness:** Off until you want it, and one keypress (`A`) to enable. Out-of-the-box process detection finds 11+ coding agents in your panes; optional observational hooks add verified `working` / `needs-input` badges, subagent trees, longest-waiting jump (`n`), inline replies (`>`), and desktop or tmux alerts.

<a id="requirements-and-support"></a>
<a id="install"></a>

## Quick start

**Requirements:** Linux or macOS with **tmux** (tested with 3.7c and 3.8), **fzf** (tested with 0.74.4), **Bash 4.4+** (tested with 5.3.9), standard `awk` and `ps`, and `less` for the optional enlarged preview. Default Unicode icons need no Nerd Font. **Python 3** is required for the `canopy` CLI (including setup and diagnostics), lifecycle adapters, and optional working-state animation; the basic sidebar works without it.

1. With [TPM](https://github.com/tmux-plugins/tpm), add this to `~/.tmux.conf` before `run '~/.tmux/plugins/tpm/tpm'`:

   ```tmux
   set -g @plugin 'jonmosco/tmux-canopy'
   set -g @tmux-canopy-agents 'on'   # optional: enable AI agent awareness by default (or toggle anytime with A)
   ```

2. Press **prefix + I** to install.
3. Press **prefix + T** to open or close the sidebar (with tmux's default prefix: **Ctrl-b**, then **Shift-t**). Press `?` inside it for context-sensitive actions and the full key reference.

### First steps

- **Browse without losing your place:** `j` / `k` (or arrow keys / mouse click) moves the selection highlight. The green dot marks your active content pane, which stays independent while you browse and preview other panes.
- **Focus a pane and bounce back:** Press `Enter` on any row to focus that target (or `Ctrl-l` / `Ctrl-h` to step out of the dock). Press `prefix + Alt-t` to return focus to Canopy, and press it again to return to your previous content pane (`prefix + T` opens or closes the sidebar).
- **Find anything:** Press `/` to filter the current view, or `Ctrl-g` to search all sessions, windows, and panes, including folded branches. Press `Esc` to clear a filter.
- **Turn on AI agent features:** Press `A` in the sidebar to toggle agent awareness on or off on the fly. For verified lifecycle state (`working`, `needs-input`, subagents, and pending requests), run `~/.tmux/plugins/tmux-canopy/canopy setup` once (see [AI agent monitoring](#ai-agent-monitoring)).
- **Get help & diagnostics:** Press `?` for actions and keys for the current view, or `g` for the symbol and color legend. Run `~/.tmux/plugins/tmux-canopy/canopy doctor` (or press `a` → `Diagnostics` in the sidebar) to verify requirements, bindings, and hooks.

<details>
<summary><strong>Manual installation (without TPM)</strong></summary>

Clone the repository:

```bash
git clone https://github.com/jonmosco/tmux-canopy.git ~/.tmux/plugins/tmux-canopy
```

Add this to `~/.tmux.conf` (or `~/.config/tmux/tmux.conf`):

```tmux
run-shell '~/.tmux/plugins/tmux-canopy/tmux-canopy.tmux'
```

Load it into a running tmux server:

```bash
tmux run-shell "$HOME/.tmux/plugins/tmux-canopy/tmux-canopy.tmux"
```

Add `~/.tmux/plugins/tmux-canopy` to your `PATH` if you want the short `canopy` CLI command (`canopy setup`, `canopy doctor`).
</details>

<a id="features"></a>

## Essential controls

### Navigate & filter

| Key | Action |
|---|---|
| `j` / `k`, `Ctrl-j` / `Ctrl-k`, arrows | Move selection down / up |
| `Enter` | Focus the selected target (and close the popup in popup mode) |
| `h` / `l` | Collapse / expand selected branch |
| `H` / `L` | Collapse / expand all branches |
| `Ctrl-h` / `Ctrl-l` | Focus the pane to the left / right from a dock (`Ctrl-h` stays Backspace while searching) |
| `Ctrl-o` | Return selection highlight to your active pane (or its visible parent) |
| `/`, then `Esc` | Filter rows by search query, then clear |
| `Ctrl-g` | Search all sessions, windows, and panes, including folded branches. Your last five sessions appear first. |
| `prefix + Alt-s` | Return to this client's previous session, even with the sidebar closed. Press again to switch back. |
| `1` / `2` / `3` / `4` | Switch view: Tree / Processes / Buffers / Agents (when agent mode is on) |
| `F` / `Ctrl-f` | Open filters for the current Tree or Agents view |
| Mouse | Click selects, double-click focuses, wheel scrolls, border drag resizes (`set -g mouse on`) |

### Sessions, windows & panes

| Key | Action |
|---|---|
| `a` | Open native tmux action menu for the selected session, window, pane, process, or buffer |
| `s` / `v` | Split selected pane horizontally / vertically (inherits selected pane's directory) |
| `t` | Create new window in the selected session (inherits selected pane's directory) |
| `S` / `N` | Create session named for the git repo (or `session-N`) / prompt for session name |
| `r` | Rename a session or window, or name a verified agent task on a pane row |
| `z` | Toggle zoom (`[Z]`) on the selected pane or window |
| `b` | Break selected pane into its own window |
| `m` / `c` | Mark source window or pane for two-stage move or link / cancel move mode |
| `x`, then `x` | Confirm deletion of a pane, window, session, or paste buffer |
| `u` / `U` | Clear unread notifications on selected target / all targets |
| `prefix + Space` | Cycle content-pane layouts while leaving the docked sidebar untouched |

### AI agents (optional)

| Key | Action |
|---|---|
| `A` | Toggle agent awareness on or off for this client |
| `4` | Open the dedicated Agents view |
| `n` | Jump to the longest-waiting agent needing input (or oldest unread completed agent) across all sessions |
| `>` | Send a line of text to the selected pane without leaving your current pane |
| `i` | Cycle the docked bottom drawer between **Terminal preview**, **Agent inspector**, and **Agent list** |

### Sidebar & help

| Key | Action |
|---|---|
| `p` / `P` | Show or hide the preview drawer / open enlarged terminal preview in `less` |
| `[` / `]` / `w` | Narrower / wider / cycle width presets |
| `f` | Show or hide the action footer |
| `?` | Open scrollable Help (starts with actions for the current view and selection) |
| `g` | Open scrollable symbol and color Legend |
| `Ctrl-r` | Refresh tree and preview |
| `Ctrl-q` (`q` / `Esc` in popup) | Close Canopy |
| `prefix + Alt-t` | Focus Canopy or return to the previous content pane; open Canopy if closed |

## AI agent monitoring

Agent awareness is built in and easy to turn on in two steps:

### 1. Turn on agent mode (zero config)

Press **`A`** inside the sidebar to toggle agent mode for your client, or enable it by default in `~/.tmux.conf`:

```tmux
set -g @tmux-canopy-agents 'on'
```

Out of the box, Canopy detects running agent processes across your panes and enables the dedicated **Agents view (`4`)**.

### 2. Enable rich lifecycle state (one command)

Process detection alone works immediately (showing `[process]` in the Agents view). For verified lifecycle state (`working`, `needs-input`, `turn-ended`), pending permission/question details, and subagent trees, run the interactive setup once (requires Python 3):

```bash
~/.tmux/plugins/tmux-canopy/canopy setup
```

Pick your installed agents (or type `detected` / `all`), then restart any running agents inside tmux so they load the new hooks (Codex also asks you to trust new hooks via `/hooks`). You can also manage adapters individually with `canopy integration install <agent>` (`claude`, `codex`, `opencode`, `gemini`, `cursor-agent`, `agy`, `pi`, `omp`, `copilot`, `grok`) and check live reporting with `canopy doctor`. Adapters are strictly observational and never auto-approve or block tools. See [Agent lifecycle adapters](docs/reference.md#agent-lifecycle-adapters).

### What agent mode adds

- **Task names:** Press `r` on an agent pane in `4` or use `a`, then `T` on a compact window. A name like `Fix sidebar flicker` follows that conversation across turns and resumes on the same tmux server. Clear the field and press Enter to use the agent's reported title again. `Ctrl-g` finds both names. [Details](docs/reference.md#agent-task-names)
- **Status & subagents in the tree:** In the default quiet appearance, working agents show `▷` (a pulsing `●` when animation is enabled), waiting agents show `!` with the pending command or question on a dim line underneath, and folded windows/sessions roll counts up as `◆` and `▷`. Running subagents appear indented beneath their parent pane.
- **Jump (`n`) and inline reply (`>`):** Press `n` to jump to the agent that has been waiting for you longest (or the oldest unread finished agent if none are waiting) across all sessions; repeated presses cycle to the next-longest. *(Verified reports expire after 15 minutes without an update so abandoned sessions do not stay in the queue.)* Press `>` to send a prompt or confirmation line to the selected pane without switching focus; the preview refreshes immediately.
- **Agent filters (`4`, then `F`):** Filter by status (all, needing input, working, completed with unread notifications, or interrupted) and optionally by Git repository root. Filters stay separate from Tree filters, while `n` and `Ctrl-g` remain global.
- **Agent inspector & Agent list (`i` in a docked sidebar):** Press `i` to cycle the docked bottom drawer (default height **25%**, toggled with `p`) between **Terminal preview**, **Agent inspector** (a structured card showing state, verification trust, working directory, optional Git repo/branch with an on-demand `N changed (+A −D)` dirty summary, location, and active request/command), and **Agent list** (a compact list of every agent across all sessions with state, `session:window.pane`, brief status/request, and unread badge). *(In `popup` mode, the drawer always shows the Terminal preview.)* See [Preview and Agent inspector](docs/reference.md#preview).

| Agent | Found by process | Lifecycle adapter | Needs input | Subagents |
|---|---|---|---|---|
| Claude Code | ✅ | ✅ hooks | ✅ | ✅ |
| Codex | ✅ | ✅ hooks | ✅ | ✅ |
| OpenCode | ✅ | ✅ plugin (1.18.29+ and 2.x) | ✅ permissions and questions | ✅ |
| Gemini CLI | ✅ | ✅ hooks | ✅ tool permissions | – |
| Cursor Agent (`agent`) | ✅ | ✅ hooks, partial | – no permission event | ✅ |
| Antigravity (`agy`) | ✅ | ✅ hooks | – no permission event | ✅ |
| Pi and Oh My Pi | ✅ | ✅ extension | ✅ extension prompts | – |
| GitHub Copilot CLI (`copilot`) | ✅ | ✅ hooks | ✅ permission and question prompts | – |
| Grok Build (`grok`) | ✅ | ✅ hooks | ✅ permission prompts | – |
| Crush | ✅ | – not yet; Crush exposes only a pre-tool hook | – | – |
| Hermes Agent (`hermes`) | ✅ | – not yet | – | – |

## Configuration

Place settings in `~/.tmux.conf` **before** the plugin’s `run-shell` or TPM line:

```tmux
set -g @tmux-canopy-position 'left'          # left or right
set -g @tmux-canopy-width '42'               # sidebar width in columns
set -g @tmux-canopy-mode 'sidebar'           # sidebar, popup, or auto
set -g @tmux-canopy-scope 'global'           # global or window
set -g @tmux-canopy-appearance 'quiet'       # quiet, folders, or ascii
set -g @tmux-canopy-density 'normal'         # normal, minimal, compact, detailed (detailed adds a second line to panes and sessions)
set -g @tmux-canopy-labels 'tmux'            # tmux or places (preview)
set -g @tmux-canopy-git-context 'off'        # off or branch
set -g @tmux-canopy-directory-refresh 'off'  # on + source scripts/directory-prompt.sh
set -g @tmux-canopy-footer 'on'              # on or off
set -g @tmux-canopy-preview 'off'            # on or off
set -g @tmux-canopy-preview-height '25%'     # drawer height
```

See the [full configuration reference](docs/reference.md#configuration) for every option.

### Display mode (`sidebar`, `popup`, or `auto`)

Canopy docks as a 42-column left sidebar by default. Use `popup` for a floating `tmux display-popup` that never alters pane geometry, or `auto` to dock on wide windows and switch to a popup below a width threshold:

```tmux
set -g @tmux-canopy-mode 'auto'            # sidebar, popup, or auto
set -g @tmux-canopy-popup-threshold '100'  # auto switches below this width
set -g @tmux-canopy-popup-width '85%'      # percentage or columns
set -g @tmux-canopy-popup-height '80%'     # percentage or lines
```

See [Display modes](docs/reference.md#display-modes).

### Appearance, themes, and Git context

- **Layout styles (`@tmux-canopy-appearance`):**
  - `quiet` (default): follows tmux's session → window → pane order, collapses single-pane windows into one row, dims idle shells, and places directory/branch details on the right.
  - `folders`: groups panes by working directory with boxed view titles and tree guides.
  - `ascii`: `quiet` layout using plain ASCII symbols instead of Unicode glyphs (or set `@tmux-canopy-icon-theme 'nerdfont'` if your terminal uses a Nerd Font).
- **Color themes (`@tmux-canopy-theme`):** `ansi` (default) inherits accent, border, and selection colors from your tmux theme; built-in dark and light presets (`catppuccin-mocha`, `catppuccin-latte`, `tokyo-night`, `tokyo-night-day`, `dracula`, `nord`, `gruvbox-dark`, `gruvbox-light`, `github-dark`, `github-light`, `rose-pine`, `rose-pine-dawn`, `kanagawa`, `everforest`, `one-dark`, `solarized-dark`, `solarized-light`, and more) provide self-contained palettes; `@tmux-canopy-color-<role>` overrides individual slots; `fixed` uses Canopy's classic palette; `mono` disables color. See [Appearance](docs/reference.md#appearance) and [Icons](docs/reference.md#icons).
- **Git branch context (`@tmux-canopy-git-context 'branch'`):** Shows `⎇ branch` (or `detached@<commit>`) in the tree and quick switcher, and adds an on-demand worktree dirty summary (`N changed (+A −D)`) to the Agent inspector (`i`). Toggle branch or directory details live from the tmux command prompt (`prefix :`) with `canopy-branch` and `canopy-directory`. Canopy reads Git metadata without holding index locks (`--no-optional-locks`) and never modifies repository state.

### Alerts

Canopy can notify you when an agent needs input, finishes, or is interrupted-or when a pane rings the bell or goes silent-even when the sidebar is closed. Alerts are off by default and skipped while you are looking at that pane:

```tmux
set -g @tmux-canopy-alerts 'both'         # off, desktop, tmux, or both
set -g @tmux-canopy-alert-events 'agents' # agents, bell, silence, activity, or all
set -g @tmux-canopy-alert-sound 'default' # off, default, or a sound name
set -g @tmux-canopy-alert-detail 'brief'  # brief or full (includes last reply/line)
```

```text
Claude Code needs input · shop-api
work:2 · Fix the flaky login test
Run the test suite: make test
```

- **`desktop`** uses [terminal-notifier](https://github.com/julienXX/terminal-notifier) or `osascript` on macOS, and `notify-send` on Linux. On macOS, install `terminal-notifier` (`brew install terminal-notifier`) so clicking a notification focuses your terminal and switches straight to that pane.
- **`tmux`** shows a 5-second status message on attached clients (works over SSH).
- Run `canopy alerts test` to send a test notification and verify delivery. See [Alerts](docs/reference.md#alerts).

## How it works & limitations

- **No daemon.** Canopy is Bash, `awk`, and `fzf` driven by tmux hooks. Between events, only short-lived bounded helpers run.
- **One snapshot per refresh.** A single tmux call collects every session, window, pane, and client; `awk` renders the tree and `fzf` reloads in place without restarting the UI.
- **Event-driven & verified.** Hooks for ordinary panes are gated inside tmux with `if-shell -F` so they start no shell at all when no sidebar is open. Agent hook reports are verified against the live pane process ID and start time, so a restarted agent never inherits stale state.
- **Clean tmux integration.** Canopy wraps `prefix + n`, `p`, `0`–`9`, `Tab`, and `Space`, and clicking or scrolling the status line, for sidebar-aware navigation and layouts (disable with `@tmux-canopy-smooth-navigation 'off'`), and restores previous bindings and options when turned off.
- **Limitations:**
  - Only one client can own a docked sidebar per tmux server; other clients can use `@tmux-canopy-mode 'popup'`.
  - A `cd` inside a shell without another tmux event needs `Ctrl-r` to update the directory label unless you enable the opt-in prompt notifier (`@tmux-canopy-directory-refresh 'on'`).
  - Desktop alerts run on the tmux host; over SSH, use `@tmux-canopy-alerts 'tmux'`.
  - Confirmed deletions (`x` then `x`) have no undo.

See [Architecture](docs/reference.md#architecture) and the [roadmap](ROADMAP.md) for more details.

## Development, contributing, and license

Run the full test suite (syntax checks, ShellCheck, and isolated integration suites on private tmux servers):

```bash
bash tests/run.sh
```

Bug reports, feature requests, and pull requests are welcome at [github.com/jonmosco/tmux-canopy/issues](https://github.com/jonmosco/tmux-canopy/issues). See [CONTRIBUTING.md](CONTRIBUTING.md), [AGENTS.md](AGENTS.md), [docs/releasing.md](docs/releasing.md), and [CHANGELOG.md](CHANGELOG.md).

Licensed under the [Apache License, Version 2.0](LICENSE).
