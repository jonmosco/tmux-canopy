# Competitors: Herdr, SessionX, and tmux navigation helpers

## What are these products, and what do their current primary sources actually support?

### Takeaway
Herdr is a separate terminal/agent runtime, whereas SessionX is an on-demand tmux session picker; neither is simply another persistent tmux sidebar. The closest direct comparisons are tmux-pane-tree and tmux-agent-sidebar. Sources below were retrieved on 2026-11-11; these are documentation-verified claims, not hands-on test results.

### Cited Findings

**Herdr — distinguish Herdr TUI from the newer Herdr app.**
- The `herdrdev/herdr` repository describes a Rust terminal multiplexer owning its terminals, with a background server, detach/reattach, workspaces, panes, agent state, SSH machines, plugins, keyboard and mouse interaction, and CLI/socket automation. It is not an observer plugin for an existing tmux workspace. Its README explicitly distinguishes restoring layouts/resuming supported agents after restart from preserving the original processes. — [Repository README](https://github.com/herdrdev/herdr/blob/ee5bfb5041bb3e4a49d591c72308aae3c81ecdde/README.md)
- Current TUI docs say Herdr can run *inside* tmux, but cannot inspect tmux sessions started *inside* Herdr panes: it sees the tmux process instead of the agent. This is decisive evidence against calling it a tmux sidebar. — [Herdr TUI agents](https://herdr.dev/tui/docs/agents/)
- TUI agent detection combines process identification and screen manifests; reported lifecycle state takes precedence where available. Supported agents have differing integration requirements; Gemini and Cline are explicitly marked “less tested.” Unknown screen shapes can fall back to idle rather than blocked; Antigravity/Grok idle does not imply background jobs are finished. — [Herdr TUI agents](https://herdr.dev/tui/docs/agents/)
- Blocked/working/done states roll up to tabs and workspaces. The sidebar is explicitly an attention-management workflow, so “Canopy uniquely shows which agent needs attention” would be unfair. — [Herdr TUI agents](https://herdr.dev/tui/docs/agents/)
- The current homepage instead promotes **Herdr app**, backed by **herdr-core**, with editable layouts/mods, SSH machines, mobile clients, and OSC 7501 agent status. It links the original project separately as “Herdr TUI.” Do not attribute app/mobile/OSC-only claims to TUI indiscriminately. — [Current Herdr homepage](https://herdr.dev/); [separate app repository](https://github.com/herdrdev/herdr-app); [separate core repository](https://github.com/herdrdev/herdr-core)

**SessionX — session/project discovery in a popup, with more than session switching.**
- `omerxx/tmux-sessionx` is the relevant project (not similarly named unrelated repositories). The default `prefix + O` opens an fzf popup over sessions; entering a new name creates a session. It supports rename/delete, window mode and previews, directory expansion, configurable custom paths, zoxide, tmuxinator, and fzf-marks integration. — [SessionX README](https://github.com/omerxx/tmux-sessionx/blob/8df6df56639acedb5343a6db02cf58120ff09ef7/README.md)
- Its “tree mode” is documented as a **sessions/windows hierarchy in the preview**, replacing the normal preview; this is not evidence for a persistent docked sessions/windows/panes navigator. Do not claim “no tree support,” but do not give it the same tree-navigation semantics as Canopy. — [SessionX configuration and keys](https://github.com/omerxx/tmux-sessionx/blob/8df6df56639acedb5343a6db02cf58120ff09ef7/README.md#configure-️)
- README prerequisites list TPM, fzf, fzf-tmux and bat, with zoxide optional. However an explicit option uses `fzf --tmux` instead of fzf-tmux on fzf >=0.53. Its README also documents optional asynchronously loaded git branch labels. Avoid outdated claims that fzf-tmux is always required or that it lacks Git context. — [SessionX README](https://github.com/omerxx/tmux-sessionx/blob/8df6df56639acedb5343a6db02cf58120ff09ef7/README.md)
- The documented workflow is inside tmux; README says it is not designed for use outside tmux. No agent lifecycle/attention workflow is documented in this README; record this as **not documented**, not proof that any customization is impossible. — [SessionX README](https://github.com/omerxx/tmux-sessionx/blob/8df6df56639acedb5343a6db02cf58120ff09ef7/README.md)

**tmux-pane-tree — close general-workspace sidebar alternative.**
- Persistent left session/window/pane tree, follows windows, Enter focuses a pane; add/rename sessions and windows, close panes, pane filters, hide-panes mode, jump-list back/forward. It uses a Python curses UI plus Bash; requires tmux >=3.0, Python 3 and Bash >=4.0. This provides a meaningful alternative to Canopy's fzf-based UI and Bash >=4.4 requirement. — [README](https://github.com/sandudorogan/tmux-pane-tree/blob/ae50f232cd022e2bd3805aacc4370a34ad634d40/README.md)
- Hook badges cover Claude, Codex, Cursor, OpenCode, Pi and Kiro; running, subagent-running, needs-input, done, error and command-center are documented. Needs-input clears on focus, done lasts until next run; command-center detection reads visible UI and updates on a two-second sidebar refresh. These semantics matter more than a binary “agent support” checkbox. — [README](https://github.com/sandudorogan/tmux-pane-tree/blob/ae50f232cd022e2bd3805aacc4370a34ad634d40/README.md)
- Optional installer backs up configurations but replaces Codex's single `notify` line; Cursor needs-input is inferred from `permission_denied` failures, and Codex subagent-completion suppression is best-effort. The project's former `tmux-sidebar` names are supported for a one-release migration cycle, creating naming ambiguity with the unrelated tmux-plugins project below. — [Agent hooks and migration notes](https://github.com/sandudorogan/tmux-pane-tree/blob/ae50f232cd022e2bd3805aacc4370a34ad634d40/README.md)

**tmux-agent-sidebar — agents-first sidebar with worktree lifecycle.**
- Tracks Claude Code, Codex and OpenCode panes across sessions/windows. Documents prompts, tools, response previews, background shells, wait reasons, progress and subagent trees; Git tab, activity log and desktop notifications. Worktree spawn and teardown include window/worktree/branch. — [README](https://github.com/hiroppy/tmux-agent-sidebar/blob/1e72a39debcaeceeed92a4d2b99649edbc7deb0f/README.md)
- Installs a prebuilt binary or builds from source; development uses Cargo. Requires tmux >=3.0, while GitHub CLI is optional for PR numbers. Hooks/plugin bridge require agent-specific setup. `prefix + e` toggles current window, `prefix + E` everywhere. These are genuine strengths relative to a navigation-only tool, not scope violations to count against it. — [README](https://github.com/hiroppy/tmux-agent-sidebar/blob/1e72a39debcaeceeed92a4d2b99649edbc7deb0f/README.md)

**Sesh — CLI/project launcher and configurable session picker.**
- Go-installable CLI using tmux and zoxide, with built-in picker or fzf/television/gum integration. Supports configured startup commands/windows/panes, session naming, clone/connect, mkdir/connect, last-session and worktree/repo-root navigation. Current documentation also includes window list/connect, so “session-only” is too absolute. — [Sesh README](https://github.com/joshmedeski/sesh/blob/e098186cbcfbedd68afb92552dae0f447e97c445/README.md)
- Built-in picker optionally previews live tmux panes/configured commands/directories and can display window names, but window names in session-picker rows are display-only. Preview watch mode polls active tmux sessions at 500 ms by default. Its coding-agent *skill* teaches agents to use sesh; that is not equivalent to observing agents' lifecycle state. — [Sesh README](https://github.com/joshmedeski/sesh/blob/e098186cbcfbedd68afb92552dae0f447e97c445/README.md)

**Native tmux choose-tree — essential no-extra-plugin baseline.**
- Native choose-tree already offers session/window/pane hierarchy, collapsing, preview, name search, format filtering, sort, tagging, kill, and commands on tagged items. Canopy must not be presented as inventing these capabilities. choose-tree puts a pane into an interactive selection mode rather than providing Canopy's documented follow-you dock. — [upstream manual, choose-tree](https://github.com/tmux/tmux/blob/master/tmux.1)
- The fetched master manual is dated 2026-11-09 and includes newer floating-pane/fuzzy-picker functionality. Do **not** assume those additions exist in every user's released tmux; version-gate examples instead of copying master commands into a broad comparison. — [upstream manual](https://github.com/tmux/tmux/blob/master/tmux.1)

**tmux-plugins/tmux-sidebar — file tree, not workspace tree.**
- Opens a directory tree for the current path, remembers per-directory width, offers toggle-without-focus and toggle-with-focus, and tries to preserve pane layout. Requires tmux >=1.9; tree recommended but optional. This is an adjacent filesystem convenience, not a competitor for session/agent navigation. — [README](https://github.com/tmux-plugins/tmux-sidebar/blob/a41d72c019093fd6a1216b044e111dd300684f1a/README.md)

### Inferences
- A fair primary segmentation is **observe/navigate existing tmux**, **discover/create project sessions**, and **own/run agent terminals**. Users can reasonably combine a launcher such as SessionX/Sesh with Canopy; this is an inference from their documented workflows, not verified coexistence testing. — [SessionX](https://github.com/omerxx/tmux-sessionx); [Sesh](https://github.com/joshmedeski/sesh); [Canopy](https://github.com/jonmosco/tmux-canopy)
- Herdr's server is a positive capability for terminal ownership, remote connectivity and reattachment; “daemon-free” is an architectural preference, not a demonstrated speed/reliability advantage. — [Herdr README](https://github.com/herdrdev/herdr); [Canopy README](https://github.com/jonmosco/tmux-canopy)

### Gaps
- No hands-on compatibility, latency, CPU, memory, accessibility or large-workspace benchmarks were run. No justified basis for “fastest,” “lightest,” or “most reliable.”
- Per-agent feature parity for tmux-agent-sidebar needs its dedicated support matrix before claiming all metadata exists for all three agents. README-level broad claims are insufficient.
- Workmux, claude-squad, agent-deck and tmux-fzf were not independently audited in this bounded assignment; existing Canopy README statements about them are not treated here as competitor primary evidence.

## What maturity and maintenance signals are defensible?

### Takeaway
Current commits show activity for the named modern alternatives, but recency and release counts are not reliability measures. Main-branch documentation can describe functionality newer than published binaries, particularly for tmux-agent-sidebar.

### Cited Findings
GitHub REST repository, default-branch commit and latest-release endpoints were queried directly on 2026-11-11. All six repositories returned `archived: false`. “No release returned” below means the latest-release response supplied no release tag, not that the project is abandoned.

| Project | Repository created | Latest default-branch commit date observed | Latest GitHub release returned | Primary metadata sources |
|---|---|---|---|---|
| Herdr TUI | 2026-03-27 | 2026-10-29 | v0.9.5, 2026-10-14 | [repo](https://api.github.com/repos/herdrdev/herdr), [commits](https://api.github.com/repos/herdrdev/herdr/commits?per_page=1), [release](https://github.com/herdrdev/herdr/releases/tag/v0.9.5) |
| SessionX | 2023-12-05 | 2026-10-21 | No tag returned | [repo](https://api.github.com/repos/omerxx/tmux-sessionx), [commits](https://api.github.com/repos/omerxx/tmux-sessionx/commits?per_page=1), [release endpoint](https://api.github.com/repos/omerxx/tmux-sessionx/releases/latest) |
| tmux-agent-sidebar | 2026-04-05 | 2026-11-06 | v0.13.0, 2026-06-18 | [repo](https://api.github.com/repos/hiroppy/tmux-agent-sidebar), [commits](https://api.github.com/repos/hiroppy/tmux-agent-sidebar/commits?per_page=1), [release](https://github.com/hiroppy/tmux-agent-sidebar/releases/tag/v0.13.0) |
| tmux-pane-tree | 2026-03-13 | 2026-10-25 | No tag returned | [repo](https://api.github.com/repos/sandudorogan/tmux-pane-tree), [commits](https://api.github.com/repos/sandudorogan/tmux-pane-tree/commits?per_page=1), [release endpoint](https://api.github.com/repos/sandudorogan/tmux-pane-tree/releases/latest) |
| Sesh | 2023-12-27 | 2026-11-06 | v2.34.0, 2026-10-25 | [repo](https://api.github.com/repos/joshmedeski/sesh), [commits](https://api.github.com/repos/joshmedeski/sesh/commits?per_page=1), [release](https://github.com/joshmedeski/sesh/releases/tag/v2.34.0) |
| tmux-plugins/tmux-sidebar | 2014-09-03 | 2022-12-08 | No tag returned | [repo](https://api.github.com/repos/tmux-plugins/tmux-sidebar), [commits](https://api.github.com/repos/tmux-plugins/tmux-sidebar/commits?per_page=1), [release endpoint](https://api.github.com/repos/tmux-plugins/tmux-sidebar/releases/latest) |

- Herdr offers versioned documentation (latest shown as 0.9.5), while tmux-pane-tree documents tests using fake tmux; Sesh and tmux-pane-tree expose CI test badges. These indicate maintenance infrastructure, not proof of correctness. — [Herdr docs](https://herdr.dev/tui/docs/agents/); [pane-tree README](https://github.com/sandudorogan/tmux-pane-tree); [Sesh README](https://github.com/joshmedeski/sesh)

### Inferences
- SessionX and Sesh have longer public repository histories than the 2026-created agent sidebars/Herdr, but that alone does not establish better support or stability. The much older file-tree sidebar has no observed default-branch commit since 2022; “low recent activity” is fair, “abandoned” is not established. — [metadata sources in table](https://api.github.com/repos/tmux-plugins/tmux-sidebar)
- Record **source branch/commit and retrieval date** in a comparison footer; use release-specific verification before promising that a downloaded binary has a main-branch feature. — [tmux-agent-sidebar release](https://github.com/hiroppy/tmux-agent-sidebar/releases/tag/v0.13.0); [November main-branch README](https://github.com/hiroppy/tmux-agent-sidebar/blob/1e72a39debcaeceeed92a4d2b99649edbc7deb0f/README.md)

### Gaps
- Release notes themselves were not audited feature-by-feature; dates above are API metadata, not verification of release content. Latest-release endpoints exclude some prerelease/tag-only distribution patterns.
- Maintainer responsiveness, bus factor, upgrade breakage and defect rates were not measured. Open issue counts and stars were deliberately not used as quality proxies.

## What comparison matrix would help users choose fairly?

### Takeaway
Lead with the user's job and interaction model, then explain installation and state fidelity. Avoid a wall of checkmarks optimized for Canopy's own features.

### Cited Findings
Recommended compact matrix (wording is a synthesis of cited documentation; “not documented” is deliberately narrower than “no”):

| Tool | Best-fit user goal | Interaction / workspace relationship | Agent visibility | Distinctive tradeoff |
|---|---|---|---|---|
| **Canopy** | Keep existing tmux structure visible and act on waiting agents | Persistent session/window/pane tree; popup/auto also documented; works on existing tmux | Optional process detection plus agent-specific lifecycle adapters; needs-input jump and inline text reply | Bash/awk/fzf, no additional daemon or compiled plugin binary; Python required for CLI/adapters; dock uses terminal width. [Source](https://github.com/jonmosco/tmux-canopy#readme) |
| **Native choose-tree** | Navigate/manipulate tmux without adding a plugin | On-demand session/window/pane tree mode with preview, search/filter and tagging | No turnkey agent lifecycle system documented in choose-tree | Zero extra plugin installation; already a capable baseline. [Source](https://github.com/tmux/tmux/blob/master/tmux.1) |
| **SessionX** | Find or create project sessions quickly | fzf popup; sessions/windows, previews and tree-preview mode; uses existing tmux | Lifecycle monitoring not documented | Strong zoxide/custom-path/template discovery; popup leaves screen space free when closed. [Source](https://github.com/omerxx/tmux-sessionx) |
| **Sesh** | Reuse project launch/configuration from CLI or picker | CLI, built-in picker and external picker integrations; creates/manages tmux sessions/windows | Agent skill documented, lifecycle dashboard not documented | Configured startup/layouts and project discovery; requires its CLI and backend setup. [Source](https://github.com/joshmedeski/sesh) |
| **tmux-pane-tree** | Persistent workspace tree with agent badges | Left sessions/windows/panes tree following windows | Six named agent integrations; badge semantics and fallbacks vary | Python curses + Bash; narrower documented action set, jump-list workflow, two-second refresh. [Source](https://github.com/sandudorogan/tmux-pane-tree) |
| **tmux-agent-sidebar** | Rich agent activity plus Git/worktree operations | Agents-first sidebar across existing tmux sessions/windows | Claude/Codex/OpenCode; metadata/subagents/notifications documented | Worktree create/teardown built in; binary plus hooks/plugin setup. [Source](https://github.com/hiroppy/tmux-agent-sidebar) |
| **Herdr TUI** | Run and coordinate agents in a purpose-built terminal runtime | Own workspaces/tabs/panes and server, sidebar, SSH machine aggregation | Screen manifests and/or lifecycle reports, rollups and automation | Broader runtime responsibility and remote capabilities; not an observer of existing tmux. [Sources](https://github.com/herdrdev/herdr), [detection limitations](https://herdr.dev/tui/docs/agents/) |
| **Herdr app** | Customizable agent desktop/mobile workspace | Separate app/core runtime; layouts/mods and SSH | OSC 7501 reporting agents | Separate product from TUI; do not merge feature lists. [Source](https://herdr.dev/) |
| **tmux-sidebar (tmux-plugins)** | See files beside an editor | Directory tree pane | Not its documented purpose | Different tree: filesystem, not sessions/windows/panes. [Source](https://github.com/tmux-plugins/tmux-sidebar) |

Canopy's row was checked against the **local working-tree README**, especially lines 7–11, 34, 88–160 and 191–199; the public README link is a navigable reference but may lag this checkout. Its “11 agents” headline combines integration levels (and Pi/Oh My Pi grouping); prefer naming support classes over using the raw number as a superiority claim. — [Canopy agent matrix](https://github.com/jonmosco/tmux-canopy#ai-agent-monitoring)

### Inferences
- Useful extended dimensions: (1) existing workspace vs managed terminals; (2) always-visible vs invoked-on-demand; (3) target granularity; (4) search/preview/action semantics; (5) process recognition vs screen inference vs lifecycle reports; (6) pending-input triage and acknowledgement semantics; (7) worktree/session creation; (8) dependencies/configuration edits; (9) remote/multi-machine scope; (10) version-verified maintenance evidence. These distinguish materially different workflows shown in the sources above.
- Suggested positioning: **“Choose Canopy when you want a persistent, agent-aware map of the tmux workspace you already use. Choose SessionX/Sesh for project discovery and launch; tmux-agent-sidebar for agent/worktree operations; Herdr for a separate agent terminal runtime. Try native choose-tree first if an on-demand tree is enough.”** This is editorial recommendation, not a benchmark result. — [Canopy](https://github.com/jonmosco/tmux-canopy), [SessionX](https://github.com/omerxx/tmux-sessionx), [Sesh](https://github.com/joshmedeski/sesh), [agent-sidebar](https://github.com/hiroppy/tmux-agent-sidebar), [Herdr](https://github.com/herdrdev/herdr), [tmux manual](https://github.com/tmux/tmux/blob/master/tmux.1)
- Replace the current Canopy comparison introduction's blanket “tools watch coding agents inside tmux” if adding SessionX, Sesh or Herdr: that category is inaccurate for those products. — [Canopy comparison](https://github.com/jonmosco/tmux-canopy#how-canopy-compares); primary descriptions above.

### Gaps
- Coexistence with each plugin, prefix conflicts, multi-client behavior, minimum supported released versions, and display-layout restoration need hands-on tests before publishing stronger comparison claims.
- No verified competitor absence for folding, replies or triage should be inferred solely from README omission; use “not documented in reviewed sources” unless code/docs testing establishes absence.
