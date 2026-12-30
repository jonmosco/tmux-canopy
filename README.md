# tmux-canopy

[![Release](https://img.shields.io/github/v/release/jonmosco/tmux-canopy?sort=semver)](https://github.com/jonmosco/tmux-canopy/releases/latest) [![Test](https://github.com/jonmosco/tmux-canopy/actions/workflows/test.yml/badge.svg)](https://github.com/jonmosco/tmux-canopy/actions/workflows/test.yml)

**One sidebar for every tmux session, window, and pane.** Search your workspace, preview a pane, or reply to a coding agent without switching windows.

[Quick start](#quick-start) · [Controls](#essential-controls) · [Agent setup](#ai-agent-monitoring) · [Demos](#preview) · [Reference](docs/reference.md)

[![tmux workflow in Canopy: open the quarter-width dock, split panes, run tests, start a Claude Code agent, cycle layouts, move between panes and windows, and jump to the waiting agent while its Agent inspector stays visible in the bottom preview drawer.](docs/assets/canopy-hero.gif)](docs/assets/canopy-hero.png)

<a id="features"></a>
<a id="why-canopy"></a>

The dock follows you across sessions and keeps your selection and folded branches. You can also open Canopy as a popup. It runs on tmux hooks with no daemon. Agent monitoring is optional.

<a id="requirements-and-support"></a>
<a id="install"></a>

## Quick start

On Linux or macOS, install **tmux**, **fzf**, and **Bash 4.4+**. The sidebar also uses `awk` and `ps`. You only need Python 3 for the CLI, agent integrations, and animation. [Tested versions and optional tools](docs/reference.md#requirements)

1. If you use [TPM](https://github.com/tmux-plugins/tpm), add this line to `~/.tmux.conf` before `run '~/.tmux/plugins/tpm/tpm'`:

   ```tmux
   set -g @plugin 'jonmosco/tmux-canopy'
   ```

2. Reload your configuration with `tmux source-file ~/.tmux.conf`, then press **prefix + I** to install.
3. Press **prefix + T** to open Canopy. With the default tmux prefix, that's `Ctrl-b`, then `Shift-t`.

<details>
<summary><strong>Manual installation (without TPM)</strong></summary>

```bash
git clone https://github.com/jonmosco/tmux-canopy.git ~/.tmux/plugins/tmux-canopy
```

Add this to `~/.tmux.conf` or `~/.config/tmux/tmux.conf`:

```tmux
run-shell '~/.tmux/plugins/tmux-canopy/tmux-canopy.tmux'
```

Reload that file with `tmux source-file` followed by its path, then press `prefix + T`.
</details>

### First steps

Move the highlight with `j` / `k` or the arrow keys. The green dot marks your active pane, and the highlight follows it until you browse away. Press `p` to preview the highlighted pane, `Enter` to focus it, and `prefix + Alt-t` to return to the sidebar.

If Canopy doesn't open, run `~/.tmux/plugins/tmux-canopy/canopy doctor` to check dependencies, bindings, and hooks. [Troubleshooting](docs/reference.md#failure-diagnostics-and-launch-behavior)

## Essential controls

Use keys without a prefix inside Canopy. Press `?` for help with the current view or `g` for the symbol and color legend.

| Key | Action |
|---|---|
| `prefix + T` | Open or close Canopy |
| `prefix + Alt-t` | Switch focus between the dock and your content pane |
| `prefix + Alt-s` | Switch to this client's previous session, even with the dock closed |
| `1` / `2` / `3` / `4` | Show Tree, Processes, Buffers, or Agents (when enabled); `Tab` toggles Tree and Agents |
| `/`, then `Esc` | Start a search, then leave it. Outside search, `Esc` cancels a pending move/delete or returns focus to your content pane (closes in popup mode). |
| `Ctrl-g` | Search all panes, including folded branches. Up to five recent sessions appear first. |
| `F` | Filter the Tree or Agents view |
| `h` / `l` | Fold or expand a branch. Use `H` / `L` for all branches. |
| `Ctrl-o` | Return the highlight to the active pane or its visible parent |
| `p` / `P` | Toggle the preview drawer / open a larger preview in `less` |
| `a` | Open the selected item's action menu |
| `a`, then `Q` | [Quick launch](docs/reference.md#quick-launchers) a configured command in a new window in the selected directory |
| `s` / `v` | Split horizontally / vertically in the selected pane's directory |
| `t` / `S` / `N` | Create a window, a session named for the repository, or a session you name |
| `r` | Rename a session or window, or name a verified agent task on a pane row |
| `m` / `c` | Mark a pane or window to move / cancel the move |
| `x`, then `x` | Press twice within five seconds to delete a pane, window, session, or buffer. There is no undo. |
| `Ctrl-r` / `Ctrl-q` | Refresh / close Canopy |

[All shortcuts](docs/reference.md#first-steps) · [Mouse controls](docs/reference.md#mouse) · [Moving panes and windows](docs/reference.md#moving-windows-and-panes) · [Layouts](docs/reference.md#content-layouts)

## AI agent monitoring

**Find running agents:** Press `A` to enable detection for this tmux client, then `4` to see agent panes across sessions. No setup is required. Detection tells you which agent is running, but not whether it needs input.

**See status and requests:** Install the optional hooks or plugins with Python 3:

```bash
~/.tmux/plugins/tmux-canopy/canopy setup
```

Choose your agents or enter `detected` to install all detected integrations. Restart the agents inside tmux. In Codex, review and trust the hooks with `/hooks`. If you still see only a process name, run `~/.tmux/plugins/tmux-canopy/canopy doctor`.

**Agent cards:** Set `@tmux-canopy-agent-layout 'cards'` in tmux and press `4`. Each agent gets one selectable card with a status stripe, state duration when available, and task or request. Use `j` and `k` to move between cards. [Card layout and optional Git counts](docs/reference.md#agent-cards)

Press `i` in the dock to inspect how long the agent has been in its current state. To include Claude Code and Codex prompt and reply excerpts, set `@tmux-canopy-inspector-exchange on`. This stores conversation text in tmux pane options visible to other clients on the server. It defaults to off.

### What agent mode adds

| Task | Shortcut |
|---|---|
| Find a waiting or interrupted agent across all sessions | `n` visits the longest wait first, then falls back to unread completions if none are waiting |
| Inspect a question, command, or Git changes | `i` cycles the dock's terminal preview, agent inspector, and agent list |
| Reply without switching panes | `>` sends a line and Enter to the selected pane |
| Filter by status or repository | `4`, then `F` |
| [Name a task](docs/reference.md#agent-task-names) | `r` on an agent pane, or `a`, then `T` on a compact window. `Ctrl-g` searches aliases and reported titles. |

<details>
<summary><strong>Supported agents and integration capabilities</strong></summary>

Canopy detects all of these by process. The other features depend on the integration.

| Agent | Integration | Needs input | Subagents |
|---|---|---|---|
| Claude Code, Codex | Hooks | Yes | Yes |
| OpenCode 1.18.29+ and 2.x | Plugin | Permissions and questions | Yes |
| Gemini CLI | Hooks | Tool permissions | No |
| Cursor Agent (`agent`) | Partial hooks | No | Yes |
| Antigravity (`agy`) | Hooks | No | Yes |
| Pi and Oh My Pi | Extension | Extension prompts | No |
| GitHub Copilot CLI | Hooks | Permissions and questions | No |
| Grok Build | Hooks | Permissions | No |
| Crush, Hermes Agent | Process only | No | No |

</details>

[Integration setup and troubleshooting](docs/reference.md#agent-lifecycle-adapters) · [Agent filters](docs/reference.md#agent-filters) · [Inspector](docs/reference.md#preview)

## Configuration

By default, Canopy docks on the left at 42 columns. Put any settings you want **before** the TPM or Canopy `run-shell` line in your tmux configuration, then reload it.

```tmux
set -g @tmux-canopy-mode 'auto'           # Use a popup below 100 columns
set -g @tmux-canopy-position 'right'      # Dock on the right
set -g @tmux-canopy-git-context 'branch'  # Show Git branches
set -g @tmux-canopy-agents 'on'           # Enable agent detection by default
set -g @tmux-canopy-launcher-1 'Codex|codex' # a, Q, 1 from a pane, window or session
set -g @tmux-canopy-alerts 'tmux'         # Show agent alerts in tmux, including over SSH
```

[All settings](docs/reference.md#configuration) · [Display modes](docs/reference.md#display-modes) · [Themes and component colors](docs/reference.md#appearance) · [Icons](docs/reference.md#icons) · [Git context](docs/reference.md#git-branch-context) · [Alerts](docs/reference.md#alerts)

<a id="how-it-works--limitations"></a>

### Things to know

- One client per tmux server can own the dock. Other clients can use `popup` mode.
- After `cd`, press `Ctrl-r` to refresh paths or enable [directory-change refresh](docs/reference.md#directory-change-refresh).
- Canopy wraps some tmux navigation and layout bindings. Set `@tmux-canopy-smooth-navigation 'off'` to use your own. [Navigation details](docs/reference.md#navigation-fast-paths)

## Preview

<details>
<summary>Workspace tour</summary>

[![Browse sessions, switch windows, fold branches, and toggle agent mode](docs/assets/canopy-tour.gif?v=13)](docs/assets/canopy-tour.gif?v=13)
</details>

<details>
<summary>tmux workflow</summary>

[![Split panes, run tests, start an agent, cycle layouts, move between panes and windows, and jump to the waiting agent with Canopy docked at a quarter width and its Agent inspector visible at the bottom](docs/assets/canopy-demo.gif?v=17)](docs/assets/canopy-demo.gif?v=17)
</details>

<details>
<summary>Full walkthrough</summary>

[![Search and preview panes, switch to Agents view, and open popup mode](docs/assets/canopy-walkthrough.gif?v=11)](docs/assets/canopy-walkthrough.gif?v=11)
</details>

## Development, contributing, and license

Run `bash tests/run.sh` for syntax checks, ShellCheck, and integration tests on private tmux servers.

[Contributing](CONTRIBUTING.md) · [Issues](https://github.com/jonmosco/tmux-canopy/issues) · [Architecture](docs/reference.md#architecture) · [Agent guide](AGENTS.md) · [Roadmap](ROADMAP.md) · [Releases](docs/releasing.md) · [Changelog](CHANGELOG.md)

Licensed under the [Apache License, Version 2.0](LICENSE).
