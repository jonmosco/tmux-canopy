# Changelog

## Unreleased

### Added

- Set `@tmux-canopy-agent-layout cards` for selectable multiline cards in Agents, with status stripes, elapsed time, requests and optional Git line counts.
- Quick launchers (`a`, then `Q`) run up to nine configured commands in new windows from the selected directory.
- The agent inspector shows time in the current state separately from report age. Opt in with `@tmux-canopy-inspector-exchange on` to store and show Claude Code and Codex prompt and reply excerpts.

### Fixed

- Live resizing rechecks the final pane width before releasing the resize worker so a late resize is saved.
- Sidebar startup clears macOS terminal output discard mode if an early Ctrl-o focus jump enabled it before fzf started.
- Animation ticks overwrite the frame counter without truncating it, preventing concurrent readers from seeing an empty frame number.
- The selection pointer now follows native tmux pane, window, and session switches while it is on the previously live row, matching the green `●`. The sidebar's fzf tracks whether the selected row is the live row from the last render, and the debounced refresh jumps with `Ctrl-o` only in that state; browsing another row still leaves the pointer and inspector put until you press `Ctrl-o` or return to the sidebar. `tests/focus.py` covers native pane and window switches while following and while browsed away.
- Popup mode keeps collapsed branches when reopened. `scripts/sidebar` cached keys named `FOLD`, but folds are stored under their session, window, and directory tokens, so every popup reopened with the tree fully expanded. The cache now keeps those tokens, writes them in-shell with private permissions, and guards ownership so a prior popup dismissed with `display-popup -C` cannot overwrite a newer popup's cache on late exit; `tests/popup.py` covers the fold cache and mode.
- Pressing `4` while agent mode is off now says that `A` enables it instead of leaving the view unchanged with no feedback. `tests/view_headers.py` covers the message.
- Record session visits on tmux 3.7c so previous-session navigation and recent sessions work for each attached client.
- The information popup (`a`, then `i`) renders one field per line. `scripts/info` passed `\n` inside single-quoted tmux formats, which tmux does not expand, so the whole card appeared as one line with literal `\n` sequences. The formats now use `$'...'` quoting, and `tests/info.py` covers the session, window, and pane cards.
- Wide characters are counted correctly on awks that match bytes. `text_width()` assumed `match(/^./)` returns a whole code point, but mawk (Debian/Ubuntu's default awk) and any awk in the C locale return a single byte, so CJK names and emoji counted as up to four cells each: right-edge badges were silently dropped and titles clipped early. A new `first_char()` assembles the full sequence from a lead byte when the awk measures bytes, and `quiet_clip()` shares it, which also fixes it over-consuming characters under gawk in a UTF-8 locale. Title details now clip by terminal cells instead of slicing bytes mid-character, and `tests/wide_text.py` checks widths and clipping across awk builds and locales.
- Popup mode and geometry settings are validated where they are used. `scripts/toggle` read the raw `@tmux-canopy-mode` and `@tmux-canopy-popup-*` options, so an invalid value such as `popup-width 'abc'` reached `display-popup` and opening failed, while the load-time normalization wrote options nothing consumed. The validators (`choose`/`number`/`size`) now live in `scripts/config-lib.sh` and run both at plugin load and in toggle: bad values fall back to their defaults, and mode changes still take effect without a reload. `tests/popup.py` covers the fallback.
- A dock parked by `reap-empty` keeps the requested width when no `@tmux-canopy-max-width` is set; its fallback cap was 48 while every other path and the reference default to 0 (no cap).
- `unlink` accepts windows linked into 10-19 sessions; the link-count pattern only matched counts starting with 2-9. `tests/window_actions.py` covers ten links and the last-occurrence refusal.
- "Toggle status bar" in the session and window action menus toggles that session's status line only, instead of the global option every session inherits.
- Agent names and kinds agree across surfaces: desktop/tmux alerts include Crush and use the canonical labels (`cursor-agent`, `Hermes`); the tree renderer canonicalizes `hermes-agent`; the shell hosted-agent resolver recognizes npm-style `claude` and `agy` shims like the Python scanner; and free-threaded `python3.13t` counts as a Python carrier on both paths. The question-tool list is shared from `agent_reporting`, so Codex reports also classify `elicitation` as a question. `tests/agent_detection.py` checks the parity.
- Codex `Stop`/`SubagentStop` hooks emit the required `{}` on every exit path, including a contended pane lock or a failed report, matching agent-hook's always-emit design, and the exception guard covers the same types. `tests/codex_daemon.py` holds the pane lock to prove it.

### Changed

- Sidebar components now have readable, configurable color defaults even under named themes. Header/footer/preview bands and the dock border can be overridden with `@tmux-canopy-color-{header-bg,footer-bg,preview-bg,sidebar-border}`; paths, tree guides, folders, session accents, and app icon colors have `@tmux-canopy-color-{path,guide,folder,session,icon-blue,icon-yellow,icon-red,icon-cyan,icon-purple,icon-neutral}`. Secondary/component defaults are contrast-checked against the resolved dock surface so comment colors and icons stay legible; explicit overrides remain verbatim, and header/footer/query text uses the resolved foreground. `fixed` and `mono` keep their classic behavior.
- The `dracula` preset now matches the official Dracula palette: muted text and the border use comment `#6272a4`, foreground and selection text use `#f8f8f2`, selection uses `#44475a`, and the semantic accents use official red, orange, green, and purple. The sidebar surface remains tinted from the Dracula background and accent.
- Named theme presets now use a tinted dock surface derived from the preset colors so the sidebar reads as a distinct panel: the body gets a 6% accent wash over the preset background, header/footer/preview bands use 12%/5%/4% washes, and the border mixes 50% accent with the theme border. `@tmux-canopy-color-sidebar-bg` pins the body color and lets `ansi` opt in. `ansi` without an override, `fixed`, and `mono` keep the transparent terminal background so the dock always matches a terminal theme Canopy cannot sample. `tests/theme.py` covers dark and light presets, `ansi`, fixed/mono, and the override.
- The README and landing-page preview now records a tmux workflow with the Canopy dock at one quarter width and the Agent inspector in a 25% preview drawer at the bottom of the sidebar: open Canopy, split panes, run `git status` and `npm test`, start a Claude Code agent, cycle layouts with prefix Space, move between panes and windows, and jump to the waiting agent. The preview still is the final held frame.
- Rendering, previews, and hook wrappers start fewer processes. Attached Git branch labels read `.git/HEAD` directly (including linked worktrees) instead of starting git for every render or preview; detached commits still fall back to git. Scripts resolve their own directory without a `dirname` subshell, agent hook wrappers `exec` Python without one, `sidebar-preview` reads the effective agent setting and drawer mode in one tmux call, the Agent list skips non-carrier panes without loading the process table, and hook expiry writes its timer and worker in one tmux call. On a 26-pane fixture with Git context on, `tree-source` dropped from 35.7 ms to 25.8 ms, a pane preview from 44.7 ms to 29.7 ms, and the Agent list preview from 109 ms to 19.5 ms.
- Quiet session headings named after their directory show only the branch detail instead of repeating the directory name, and the non-canonical `antigravity` command gets the same cyan icon color as `agy`.
- Apps and agents are described once in `lib/apps.tsv`, and `tree-source`, `tree-render.awk`, `process-source`, `agent-process.sh`, `alert`, and `agent_kinds.py` read that registry instead of each keeping their own alias, label, glyph, color, and hosted-package lists. `hermes-agent` now gets the Hermes glyph and icon key like `hermes`, and `agent` is recognized as a hosted Cursor Agent name across paths; `tests/agent_detection.py` checks all consumers against the registry.
- Sidebar state edits, native tmux prompts, detached menu jobs, and the keys unbound during search now share single helpers. An interrupted filter or fold edit can no longer replace the state file with an empty one, and a new single-key binding only needs adding to one search-unbind list instead of two.
- The Tree footer now includes `^q close` and keeps Help visible at the default width; Agents view labels its `i` action `inspector`, matching Help and the preview border.
- Window switches and resize drags start fewer processes. A structural navigation transition publishes a short-lived global flag, so the transitioning client's focus hooks are gated inside tmux and start no refresh shell; the transition's own settled refresh owns the update, and the flag expires five seconds after a SIGKILLed navigator. The live-resize and right-edge reload hooks now claim inside tmux's command queue, as notifications already did: one bounded worker per burst instead of one shell per column, and native drags are gated out of the sync hook entirely (mouse release commits those). On a 36-pane fixture a warm window switch dropped from 15 to 10 tmux calls and 31 to 24 process launches; a 10-column drag from 20 workers to 2-3.
- Default app glyphs no longer collide with state marks: Node/npm use `⬡` (the needs-input badge keeps `◆`), Cursor Agent uses `⊳` (folded branches keep `▸`), and Grok uses `⋈` in both the Unicode and Nerd Font themes (interrupted and delete keep `✕`). Overrides via `@tmux-canopy-icon-<app>` are unchanged.
- First-visit window switches no longer show the destination without its dock. A window tmux has not sized to the client yet took the slow navigation path, which selected the window first and swapped the dock in afterward, leaving the new window dock-less for the duration of the layout restore. The dock now moves into the hidden destination in the same command queue as the selection (one redraw), with the layout captured between the move and the selection so the proportional restore still sees pre-size geometry. `tests/navigation.py` records pane presence at selection to prove the dock is already home.
- The macOS process scan is cheaper. The snapshot loader inlines the agent-kind classification instead of calling a function per process (a full-table load dropped from ~58ms to ~44ms on a 700-process machine), and hook verification now walks just the reported process's ancestry with targeted `ps -p` queries rather than enumerating every process; a verification-only render (Claude/Codex panes, which never trigger the node/python relabel) skips the full table entirely (~44ms to ~9ms). A relabel that already loaded the snapshot is reused. `tests/agent_detection.py` checks the inlined classification against the function on live processes and that targeted verification leaves the full table unloaded.
- Focus-triggered renders reuse the relabel cache. Moving focus does not change processes, so the pointer jump on a window switch (`jump-current`) now renders with `TMUX_CANOPY_FOCUS_RENDER=1` and reuses the last full render's resolved agent kinds instead of scanning processes (~75ms to ~27ms on a node-host fixture). Full renders (Ctrl-r, agent-refresh, view switches) always re-resolve and refresh the cache; entries are keyed by pane id, pid and command, and a 5-second TTL bounds the case where a hosted agent child changes without the pane's command changing. `tests/focus_render.py` proves a focus render skips ps, a changed pane pid invalidates the entry, and an expired TTL forces re-resolution.
- Default glyphs fit one cell and read more clearly. The bell badge and the directory folder are now single-cell text glyphs (`⍾` and `▤`) that take theme color and align consistently across terminals, replacing the double-width `🔔`/`📂` emoji whose width and presentation vary by terminal. kubectl uses the helm symbol `⎈`, make uses a gear `⚙`, and Hermes uses the Mercury symbol `☿` in both the Unicode and Nerd Font themes (the old staff `⚕` risked an emoji presentation). The quiet/normal default keeps the prominent inline active marker and no per-pane path lines. Shells now show a prompt chevron `❯` (a terminal icon with Nerd Fonts) instead of a blank slot, so a shell is distinguishable from an unknown command; ASCII keeps its plain marker. `tests/icons.py`, `directories.py`, `notifications.py`, `theme.py`, and the help legend are updated.

### Added

- Filter the Tree view to active SSH sessions (`F`, then `h`, or `@tmux-canopy-filter 'ssh'`), and inspect all open SSH connections grouped by destination host in the docked `SSH list` drawer mode (`i` cycles through `SSH list` whenever at least one SSH pane is open, including when agent mode is off).
- Active `ssh`, `slogin`, `autossh`, and `mosh-client` panes now display their remote connection target (`⇄ host` or `⇄ user@host`, plus the remote folder when the remote shell reports `[user@]host:path` in `#{pane_title}`) in place of the frozen pre-SSH local directory and local Git branch across `quiet` (including session and window rollups), `folders`, `classic`, `places` labels, `Ctrl-g` quick switching, and previews. Detection runs only when an SSH pane is present and caches live SSH PIDs so steady-state refreshes add no process forks.
- Window and session terminal previews now include a live ANSI screen capture of their active content pane beneath the summary lines (including compact single-pane windows in the default `quiet` appearance), using one batched tmux metadata query plus `capture-pane`.
- `Esc` in dock mode cancels an active move, link, or armed delete when not searching, and otherwise returns focus to the window's previous content pane without closing the sidebar. `Tab` toggles between Tree and Agents view (and returns to Tree from Processes or Buffers).
- Name a verified agent task with `r` on a pane or `a`, then `T` on a pane or compact window. Names follow the agent session across turns and resumes on the same tmux server. `Ctrl-g` searches both manual aliases and reported session titles.

## 0.9.0 - 2026-12-15

### Fixed

- A second tmux server can no longer cost an agent report. The lock that serializes lifecycle hooks for a pane was named from the pane number alone, and pane ids restart at `%0` on every server, so every server on the machine shared one lock per pane number. A hook that cannot take the lock within 1.5 seconds emits its protocol output and returns without recording anything, so the agent is told it succeeded while the state is dropped. The name now carries the server pid, taken from `TMUX` rather than another tmux call.
- `tests/preview.py` no longer depends on how deep the checkout sits. Its path-abbreviation checks set `HOME` to the parent of the pane's directory, and the pane inherited the repository directory, so a checkout at the root of a filesystem left `HOME` as `/`, which `scripts/path-lib.sh` deliberately declines to shorten. The pane now gets a directory under the suite's own temporary root, and the test asserts it did.
- The tmux 3.8 pane-command monitor is actually installed now. `set-hook`'s `-B` takes the `name:what:format` subscription as its own argument, so it cannot be bundled with other flags: `-Bgu` made tmux read `gu` as the subscription and `-B -g` made it read `-g` as the command, and both failed silently behind `2>/dev/null`. On tmux 3.8 the Agents view therefore still refreshed only on focus changes and `Ctrl-r`, as it does on 3.7c. `canopy doctor` reports the monitor under `monitor:`.
- Saved sidebar geometry is restored again on tmux 3.8. `#{window_layout}` now reports a JSON layout instead of the checksummed string, and tmux offers the old string only to control-mode clients, so `lib/scale-layout.awk` rejected every layout it was given and closing a dock or moving between windows left content panes at whatever width tmux had picked. It now reads both formats, keeps writing the checksummed form that 3.8 still accepts on `select-layout`, and leaves a window holding a floating pane untouched, because that form cannot describe one. Whether the window changed size is also decided there rather than by slicing the layout string in `scripts/restore-window-layout`, which only ever worked for the old format.
- Text typed at Canopy's prompts arrives literally again on tmux 3.8. Replying to an agent with `>`, filtering by window name or pane title, renaming a session or window, and naming a new session all turned a typed apostrophe into `'\''`, because tmux 3.8 made the `%%` response placeholder escape single quotes for use inside `'...'`. The placeholder is now `%1`, which both 3.7c and 3.8 insert verbatim; it stays safe from command injection because tmux substitutes into an already-parsed argument rather than into command text.
- Tree filter text prompts no longer discard what you type when the sidebar is pane `%1`, which is the first sidebar opened on a fresh tmux server. tmux replaces `%1` in every argument of a prompt's command block, so the block's own `-t %1` target became the typed text and the filter was never stored. The response is now held in a global option, keeping pane ids out of the block. This affected tmux 3.7c as well as 3.8.
- `tests/integration.sh` checks dead-pane respawn by counting the runs a pane's own command records, instead of comparing `#{pane_pid}` before and after: tmux 3.8 reports no pid for a dead pane, so the old check compared two empty strings and could not fail for the right reason. It also now checks that a live pane keeps its process.
- Canopy now loads in OpenCode 2 and tracks execution, permission, and form events. Replace older copies of `canopy-agent-state.js` with the current adapter.
- The focus regression test counts only debounce-worker commits; conditional same-pane requests during a burst no longer produce false CI failures. The Agent-filter UI test waits for the All selection to commit and render before opening its next prompt.
- Switching windows by clicking a tab on the status line, or by scrolling the wheel over it, no longer makes the sidebar blink. Those mouse bindings now use the same one-step transition as `prefix + n`, `p`, and the number keys, instead of showing the new window first and moving the sidebar in from a follow hook. Canopy only replaces tmux's default `MouseDown1Status`, `WheelUpStatus`, and `WheelDownStatus` bindings (a binding of yours is left alone, a click off the tabs keeps its default action, and `@tmux-canopy-smooth-navigation 'off'` keeps all three native), and restores the previous bindings when turned off.

### Changed

- CI runs the release gate against both supported tmux releases instead of one. A single pinned version (3.7c) hid three tmux 3.8 breakages for months, so the Linux job is now a matrix over 3.7c and 3.8, each pinned by tarball checksum, with `fail-fast` off so a version-specific failure does not hide the other. A macOS job joins it for platform coverage that no Linux runner can give: BSD `ps` and `awk`, no `/proc`, and a real stock Bash 3.2 at `/bin/bash` for the refused-load check. Homebrew cannot pin versions the way the Linux job does, so the macOS job tracks whatever it installs and the matrix remains what guards specific tmux releases.
- Expired needs-input reports retain their last request in dim, explicitly stale context in the tree and inspector. They remain excluded from actionable attention, filters, rollups, and `n` jumps; the inspector advises verifying in the live agent before acting.
- Added a first-steps guide to the README, reference, and in-app help covering selection versus active pane, focus return, search, and help/legend shortcuts.
- Updated documentation for current headers, immediate pane-focus repainting, quiet state marks and animation, Python requirements, Agent filter persistence, and OpenCode subagents.

- The README opening now emphasizes workspace navigation, finding agents that need attention, and replying without leaving the current pane.

- The sidebar reacts sooner. Switching panes inside a window repaints the active-pane marker on the first event instead of after a 75 ms wait. The wait now only catches later events, so a rapid burst can repaint twice, once at the start and once where it settles.
- Quiet tree polish: the session you are in is now bold as well as accent-coloured, like the other session headings; with agent mode off the Tree header shows an `A enable agents` hint (the key that turns it on, in the footer's key-then-verb style) instead of `agent mode off`; and subagent lines in the quiet appearance hang off their pane with a dim `├` / `└` connector.
- Running the plugin under Bash older than 4.4 (stock macOS ships 3.2) now stops at once with one message that says to install a newer Bash with `brew install bash` and put it on tmux's `PATH`, and exits non-zero without installing anything. Before, it printed two dozen `declare: -A: invalid option` and syntax errors and returned success after a partial load. `tests/old_bash.py` covers it where an old Bash exists.
- The README describes what Canopy is rather than how it compares to other tools; the opening now carries the scope boundary that the comparison used to state.
- The tour recording reads more clearly. GitHub scales it to about 830 px wide, which makes column count and font size separate levers: columns set how large the glyphs look, font size sets the resolution agg renders at. The tour was rendered at 1228 px and arrived soft after that scaling, so it now renders at 1965 px and is downsampled into the same space, which antialiases the sidebar text instead of blurring it. The file grows from 1.2 MB to 2.1 MB. Columns stay at 100: captions share the status line with the window tabs, and narrowing the frame truncates them and makes the status-line click miss its tab (`docs/demo/record.py` records the arithmetic).

### Added

- `canopy --version` reports the newest released heading in `CHANGELOG.md`, suffixed `+unreleased` when the checkout carries entries above it, so a bug report can name a build. The changelog is already part of releasing, so there is no second place to forget to bump; a `canopy` without its changelog beside it prints `unknown`.

- A `.gitattributes` that keeps `tests/**` out of GitHub's language statistics. The suite is around 85% of the Python bytes here, enough to label a tmux plugin written in Bash, awk and fzf as a Python project. Linguist already ignores `docs/`, but its vendor list covers `testdata/` rather than `tests/`.

- The release gate rejects an em dash (U+2014) in tracked text, so the plain-dash convention holds without anyone policing it; en dashes stay allowed for number ranges and the README's capability matrix. It is skipped, loudly, outside a git checkout.

- `tests/monitor_hook.py` covers the tmux 3.8 pane-command monitor, which had no test and so was registered with unparseable `set-hook -B` flags for as long as it existed. It probes the capability rather than the version, then checks that one subscription is registered, that reloading replaces it instead of stacking another, that the format tmux stored reports a content pane's command but nothing for sidebar and slot panes, and that `canopy doctor` surfaces it. It skips where `set-hook -B` does not exist.

- `prefix + Alt-s` switches back to the previous session (`@tmux-canopy-last-session-key`, `off` to disable). `Ctrl-g` puts up to five recent sessions first without reordering the tree. Each attached client has its own history, also used when deleting the current session in Canopy.
- `prefix + Alt-t` focuses the sidebar or returns to the previous content pane without closing it; it opens Canopy when closed. Set `@tmux-canopy-focus-key` to change the key or `off` to disable it.

- `tests/prompt_targets.py` drives the Tree filter text prompts and the named-session prompt against a real attached client, on a sidebar whose pane id is the one that collides with tmux's response placeholder, and checks the response reaches Canopy's state verbatim without becoming a target or a command.

- Agents view has its own `F` / `Ctrl-f` filters for needs input, working, completed and unread, interrupted, and repository root paths. Rules combine with search, preserve Tree filters, and leave global agent jumps and the quick switcher unrestricted.

- A new README hero recording (`python3 docs/demo/record.py --demo tour`): a four-session workspace with multi-pane windows, walking the tree, jumping between windows, folding, and clicking status-line tabs, and turning agent mode on and off. The earlier agent-workflow demo moved into a collapsible section.
- `tests/status_mouse.py` clicks and scrolls the status line of a real attached client, `tests/claude_lifecycle.py` checks Claude Code's exit, restart, and pane reuse against a real process, and `tests/run.sh` runs the real-TPM install check when a TPM checkout exists.
- `scripts/navigate` accepts a `window:$session:@window` target.

## 0.8.0 - 2026-11-04

### Changed

- Updated `README.md`, `docs/reference.md`, `scripts/help`, `AGENTS.md`, `ROADMAP.md`, and `docs/directory-refresh.md` to document all current modules, theme presets and color overrides, Agent list drawer mode, and keybindings.

### Fixed

- Codex subagent hooks (`UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PermissionRequest`, `SubagentStop`, `Stop`, `Interrupt`, and `SessionEnd`) that report the child session's own `session_id` and `turn_id` are now attributed to the subagent without being dropped or overwriting the parent pane's `session` and `turn` state, including when routed through the shared `codex app-server` daemon.
- Parent Codex multi-agent collaboration tool calls (`spawn_agent`, `interrupt_agent`, `close_agent`, `send_input`, `send_message`, `followup_task`, and `resume_agent`) now enrich `"default"` subagent role labels with the spawned task name or nickname and remove interrupted or closed subagent rows and pending requests even when Codex does not emit `SubagentStop`.
- `WORKING` animation ticks (`Ctrl-t`) no longer re-run the preview drawer command 6–7 times per second, Linux pane-agent resolution now walks `/proc/<pid>/task/*/children` directly instead of spawning a full-system `ps` scan, and tmux 3.8+ pane-command monitoring ignores sidebar and slot panes, stopping `fzf` from blanking/refreshing the `Agent list` drawer and flashing `Loading ..` in the top-right corner of the agent drawer on Linux while an agent is working.

## 0.7.0 - 2026-11-02

### Added

- Built-in dark and light `@tmux-canopy-theme` presets (`catppuccin-mocha`, `catppuccin-macchiato`, `catppuccin-frappe`, `catppuccin-latte`, `tokyo-night`, `tokyo-night-storm`, `tokyo-night-day`, `dracula`, `nord`, `gruvbox-dark`, `gruvbox-light`, `github-dark`, `github-light`, `rose-pine`, `rose-pine-moon`, `rose-pine-dawn`, `kanagawa`, `everforest`, `one-dark`, `solarized-dark`, and `solarized-light`), per-role `@tmux-canopy-color-<role>` overrides (`accent`, `active`, `attention`, `error`, `muted`, `border`, `fg`, `selection-bg`, `selection-fg`), a semantic `error` slot in `lib/tree-render.awk`, light-palette icon contrast, and brightness-aware `solid` selection text.
- `@tmux-canopy-density 'detailed'` turns an expanded session into a card in the default quiet layout. When every visible pane shares one directory, that directory and its branch move from the heading's right edge to a line under the session name, so the name keeps the whole heading. Folded sessions, sessions whose panes are in different directories, and the other densities are unchanged.

### Changed

- Switching panes or windows no longer starts a `follow` or focus-refresh shell while no sidebar exists anywhere. The two hooks now carry the same in-tmux condition the other sidebar hooks use; both scripts already did nothing without a sidebar, so only the wasted process is gone.
- An interrupted agent now has its own red `✕` (`x` in ASCII), no longer the amber `!` of an agent that is asking a question. It shows on the pane row, in folded window and session roll-ups (beside `◆` when both are present), as a separate count in the Agents header (`◆1 ✕1 ▷2`), in the quiet footer (`✕ Claude Code interrupted`), and in the Agents list drawer and inspector. Mono themes keep the glyph without color. `n` still jumps to interrupted agents.
- `n` now jumps to the agent that has been waiting for you longest, then the next-longest on repeated presses, instead of following tree order. Panes that have waited equally long keep tree order, a subagent's request counts from when the subagent asked, and the unread-completion fallback is oldest first.

### Fixed

- Explicit dark `@tmux-canopy-selection-background` / `@tmux-canopy-color-selection-bg` hex colors are no longer lightened by `ansi`'s inherited background adjustment, and light inherited `status-style` backgrounds under `@tmux-canopy-theme 'ansi'` are now shaded so the selection bar remains visible on light terminals.
- The `WORKING` / `wrk` / `▷` animation now follows the active theme accent (including 256-color and `#RRGGBB` hex accents inherited from tmux under `@tmux-canopy-theme 'ansi'`, carried across `tmux run-shell` animator workers) instead of only matching bold cyan, and steps intensity across dim, normal, and bold frames.
- Agents whose `pane_current_command` is a standalone Claude Code version binary (`2.1.201` / `2_1_201`), a Node/Bun runtime or `MainThread` (such as Homebrew Gemini CLI, npm agent CLIs, and Cursor Agent), or a wrapper shell with a verified lifecycle hook now keep their agent name, icon, Tree-view attention badges, and default auto-renamed window labels across Tree, Agents, Processes, and the `i` inspector.

## 0.6.0 - 2026-10-31

### Added

- `i` now cycles the drawer through a third **Agent list** mode (`terminal` → `agent` → `agents`) with a live summary header (`N agents · ...`), attention-priority sorting (`needs-input`/`interrupted`, `working`, unread notifications, then idle), per-pane state glyph, `session:window.pane` location, agent name, brief status/question/error reason, right-edge notification badge, and an overflow footer (`… +N more`) when truncated.
- Question prompts (`AskUserQuestion`, OpenCode `question.asked` / `question.v2.asked`, Copilot `elicitation_dialog`) and interrupted turn error messages (`StopFailure`, `session.error`, `session.next.step.failed`, `errorOccurred`, `Interrupt`) are now distinguished and surfaced in the Agent inspector and Agent list drawers (`! Needs input · question` / `Question: <prompt>` and `Interrupted: <error>`).
- When `@tmux-canopy-git-context` is `branch`, the Agent inspector (`i`) appends an on-demand dirty-worktree summary (`reponame ⎇ branch · N changed (+A −D)`, or `[git:branch] | N changed (+A -D)` with ASCII icons) using `git --no-optional-locks`, shortening or omitting the suffix when narrow.
- `TMUX_CANOPY_INSTALL_ROOT` support in `canopy` so package managers using a stable symlink path do not write ephemeral store paths into agent hook configurations.

### Changed

- The Agent inspector and Agent list drawers (`i`) now display the active or most recent tool name (`Working · <tool>`) when an agent is working and has reported a tool event.
- `n` (`jump-agent`) visits panes needing input or interrupted first, then falls back to settled agent panes with an unread notification when nothing currently needs input.
- Sending text to a pane with `>` refreshes the sidebar and preview drawer immediately after the input is delivered.
- Lower refresh and preview overhead: skip animation scheduling when no working badge is present, memoize width and shared-path rendering in `lib/tree-render.awk`, index candidate agent PIDs during `ps` snapshot loads, and batch tmux queries across preview and action scripts.
- Simplified and restructured `README.md`, with a new hero demo alongside Neovim showing three live agents and subagents across sessions, `i` Agent inspector question/diff review, `>` inline replies without leaving the editor, and `n` cross-session attention jumps, plus the full navigation/popup walkthrough linked below it.

### Fixed

- Nested or child agent invocations (such as `claude -p`, `codex exec`, or another agent CLI run inside an interactive agent's shell tool, or an agent started under an editor like `nvim`) no longer hijack or overwrite the parent pane's agent identity and session state.
- When a parent agent turn ends (`Stop` / `turn-ended`) or is interrupted without running background tasks, any leftover `working` or `unknown` subagent entries whose `SubagentStop` event was missed are marked `done` so they do not remain stuck in the tree, while subagents waiting on input stay actionable.
- Opening or cycling the drawer with `i` while hidden now un-hides the preview window before updating its border label so `fzf` renders `Agent inspector` / `Agent list` on the first press.
- Preview popups and panes now handle encoded buffer (`B2:`) and directory (`DIR:`) tokens consistently, contract reporting covers `hermes` in `lib/agent-hook.py` and alert checks, and session start-path matching avoids unintended glob expansion.

## 0.5.0 - 2026-10-16

### Added

- `S` names a new session after the git repository of the selected pane (`my.project` becomes `my-project`). If that name is already taken, or the directory is not a repository, the session is still `session-N`.
- Opt-in directory-change refresh for Bash: set `@tmux-canopy-directory-refresh 'on'` and source `scripts/directory-prompt.sh` from an interactive shell. After `cd` returns to the prompt, open sidebars reload metadata with Ctrl-r semantics (selection and focus markers stay put). Off by default; no polling. See [directory-refresh.md](docs/directory-refresh.md).

### Changed

- The selected row shows a one-cell accent bar (`▌`, or `>` with ASCII icons) in the theme accent color. The gutter stays blank, so the bar does not repeat on every row.
- Secondary text (directories, idle names, footer hints, inspector details, preview label) uses a light gray on a dark status background instead of terminal faint or a mid gray. Sidebar accents follow the pane border, not `mode-style`, whose foreground is the color of text on the mode highlight and disappears on a dark terminal. A very dark inherited selection background is lifted so the selected row stays visible.
- `@tmux-canopy-theme 'ansi'` (default) inherits sidebar pointer, border, selection, and tree accent colors from tmux status, pane-border, and message styles when those styles set real colors. Close and reopen the sidebar after changing a tmux theme. `@tmux-canopy-theme 'fixed'` keeps the classic hard-coded palette; `mono` is unchanged. Explicit `@tmux-canopy-selection-background` still wins. Stock named status backgrounds such as `bg=green` are not used for selection (hex / 256-color only).
- Switching content panes updates the green active-location marker without moving the sidebar browse pointer or rewriting the Agent inspector. The drawer follows the selected sidebar row until you pick another row; leaving the sidebar for a content pane, returning to the sidebar, or pressing `Ctrl-o` still jumps the pointer to the live pane.
- Agent inspector detection shares `canopy_resolve_pane_agent` / label helpers in `lib/agent-process.sh` instead of an inline `ps|awk` copy; preview mode checks use one `canopy_preview_is_inspector` helper for the legacy `codex` alias.
- Application icons in the tree stay dim by default; full app color is reserved for the active content pane and for detected agents.
- A tmux server now admits one live dock owner at a time. Competing requests leave the owner's layout, focus, zoom and width preference unchanged and suggest popup mode, which remains independently owned. Concurrent opening is serialized and interrupted openers cannot leave a permanent claim.
- Restored the default subtle selection's full-row dark-gray background highlight instead of underlining. Explicit palette/RGB selection backgrounds and the other selection styles remain available.
- Ctrl-h and Ctrl-l leave a dock toward the left or right pane when vim-tmux-navigator forwards them to fzf. Ctrl-h remains Backspace during search, and Ctrl-j/k move the selection.
- Every appearance now names only the open view in its header instead of spending space on a permanent `Tree Agents Proc Buff` tab strip. Tree keeps its active filter, Agents keeps its state summary, Processes and Buffers put their row count on the right, and agent mode off remains explicit.
- Every view and appearance now has a responsive action footer instead of workspace or agent inventory counts. Tree advertises focus, actions, search, and help; Agents advertises focus, the next waiting agent, reply, and summary; Processes advertises focus, actions, and preview; Buffers advertises paste, actions, delete, and search. Lower-priority hints disappear as the sidebar narrows, while a waiting agent or pending move, link, or delete temporarily takes priority.
- Help now starts with the actions relevant to the selected session, window, pane, directory group, process, buffer, or agent before the full command reference. The sidebar passes the live selection into the help popup, so `?` answers what can be done at the current row first.
- Previews show a directory under your home directory as `~/…` in the window preview and the agent summary too, as the pane preview already did, leaving room for the rest of the path.
- The Agent inspector is a fixed field card: state and agent, one dim trust line (`lifecycle hook · 12s` / `snapshot only`), directory, optional git `reponame ⎇ branch` when `@tmux-canopy-git-context` is `branch`, and place (`session:window`, green `●` when that pane is the client’s active content target). A request and amber command bar appear only when present, beneath the card. No title dump, multi-part provenance, blank filler rows, Recent screen excerpt, or agent TUI footer. Short drawers keep state then a present request/command ahead of trust and place. Process-only and non-agent panes stay structured; screen hints remain explicitly unverified.
- Both preview modes share a native sharp frame; the border names `Terminal preview` or `Agent inspector`. Default `@tmux-canopy-preview-height` is `25%` (was `35%`). `i` selects mode and opens the drawer; `p` only changes visibility. Disabling agent awareness temporarily uses the terminal label and preview. Close and reopen an existing sidebar after upgrading to load the new frame and bindings.
- Each plugin load removes everything at Canopy's own tmux hook indexes (9000-9099) and command-alias indexes (9100-9199) before adding what the current settings need, instead of a fixed list of hooks. A hook an older version left at those indexes is cleared too; your own hooks and aliases at other indexes are untouched. Settings with fixed values or a number now share one check each, with the default written once.
- The README demo now starts at a blank terminal and builds a tmux workspace before opening Canopy. Its high-resolution 16:9 recording uses larger text, a cleaner tmux status line, and a visible session/window/pane workflow. Fictional repositories, branches, nested project directories, a development server, and test files make the resulting panes look like active work. The sidebar tour toggles agent monitoring, opens the built-in help, and then demonstrates cross-session agent awareness.

### Fixed

- Opening a sidebar jumps the browse pointer to the live content row again. Sticky browse still keeps the pointer put on later pane-focus changes; only the first focus publish uses Ctrl-o.
- Preview scroll-position counters no longer cover right-aligned agent names. Docked and popup previews retain their scrollbars without the overlay.
- Refresh no longer clears the sidebar before new data arrives. Explicit header updates replace input-header reset redraws and keep empty views and source recovery current without restarting fzf or losing search/selection.
- A delayed background focus snapshot can no longer overwrite a newer tree refresh, including a rename or appearance change.
- Delayed native resize callbacks no longer restore an older width or replace the saved preference. No-transition follow hooks leave live geometry alone, and close-time balancing runs only when multiple content panes become one, not on ordinary resize events.
- Dock-opening claims now normalize `ps` start-time padding before comparing process identities. On macOS, trailing spaces in `lstart` output could make a live opener look stale and let a competing terminal replace its claim.
- The default quiet sidebar could show “Sidebar data unavailable” with Git context off. Rendering discarded directory rows still accessed an absent Git label, triggering a fatal GNU awk error. Quiet no longer formats those unused rows.

## 0.4.0 - 2026-10-11

### Added

- An agent waiting on you shows what it asks for on a dim line beneath its pane: the command it wants to run, then its description or question when that says more (`make test · Run the tests`). The drawer still has the full request.
- `>` types a line into the selected pane through a tmux prompt and presses Enter, so you can answer an agent or run a command in another pane without leaving the sidebar. It is also in the pane and window action menus. The text is sent literally, never parsed by tmux or a shell.
- Preview: `@tmux-canopy-labels 'places'` names `quiet` rows by what tells them apart instead of tmux's window names, so an idle window shows its folder rather than `zsh`. The session heading carries the session's directory and branch; a subfolder of it reads ` docs`, anywhere else ` notes` with its branch; a program in the session's directory is the label (`claude`), and otherwise sits dim on the right. Windows you named keep their names, and a window spread over several places reads ` logs +1`. Off by default (`tmux`); tmux's own window names are unchanged, a custom `automatic-rename-format` keeps them in the sidebar too, and the pane preview shows tmux's name beside the label.

### Changed

- The `quiet` Tree footer says what you can do now instead of showing the same key hints: `◆ Claude Code waiting   n go   > reply` when an agent needs you, how to finish or cancel a move or link, that a delete is armed, `Esc clear   Enter focus` while searching, and otherwise `? keys   / search   4 agents`. It no longer offers the view you are already in, or `n` when nothing is waiting, and keeps only what fits a narrow sidebar. The Agents view now has the footer too, showing `Enter focus   i details   1 tree` when nothing is pending.

### Fixed

- OpenCode 2 never reported its state: it can run plugins in a shared background service with no `TMUX_PANE`, and the plugin gave up without one. It now reports from the service, and Canopy finds the pane from the session and its directory, as it does for Codex's shared daemon. Reinstall with `canopy integration install opencode` and restart the OpenCode service.
- A sidebar could outlive the terminal that opened it when Canopy missed that terminal's detach, for example across a plugin reload or from an older version, and stay behind in a window as a second sidebar. Sidebars whose terminal is no longer attached now close when a terminal attaches. The cleanup scan also read a sidebar with no target pane incorrectly, because empty tab-separated fields collapsed.
- The mouse wheel could stop scrolling the sidebar, and keys Canopy sends the sidebar could appear as `^T` or `^R` across it, for example while help was open and an agent was working. fzf pauses its screen when a command keeps it waiting for more than a second, and resuming left mouse tracking off and the terminal echoing input. Help, the legend, the actions menu, the quick switcher, filters, the preview popup, and the rename, new-session and send prompts now run without keeping fzf waiting, and returning the pointer to your pane (`Ctrl-o`, or focusing the sidebar) runs in the background, where it could take over a second with many windows.

## 0.3.0 - 2026-10-10

### Changed

- `quiet` session headings carry a dim rule to the right edge instead of a blank line between sessions, so a selection never covers an empty line and the tree is a row shorter per session. Session glyphs are tmux green, and the session you are in has a full green glyph and a cyan name, so its heading shows where you are even when folded.
- The `quiet` header counts agents in every state (`◆1 ▷2 ✓1 ○1`) instead of only the most urgent one with the total (`◆1/5`), which it still shows when the header is too narrow.

### Fixed

- Claude Code background sessions, and any agent whose hooks run without `TMUX_PANE`, never updated their pane: the reporter gave up when it could not tell which pane it was in. It now finds the pane from the process tree, or, for a background session running outside tmux, from the pane whose `claude` resumes or attaches to the same session. When two panes match, it reports to neither.
- A long Claude Code conversation that moved to a new session id (after compacting its context, `/clear`, or resume) stopped updating its pane: Canopy discarded every later report because only a fresh start could change a pane's session. The same verified Claude process now carries its state over to the new id, and a new prompt from it adopts its session even when no start event arrived. Reports from another process, and late events from the old session, are still ignored.

## 0.2.0 - 2026-10-10

### Changed

- `quiet` is now the default appearance: sessions, windows, and panes in tmux's own order, each window once, with directories and Git branches as details and idle shells dimmed. Set `@tmux-canopy-appearance 'folders'` to keep the directory-grouped tree with view tabs and tree guides (`places` is still accepted). `default` now means `quiet`, and `ascii` is `quiet` without Unicode glyphs.
- In `quiet`, a session named after its directory no longer repeats that directory on its heading; its branch, when shown, still appears.
- The README demo and walkthrough are recorded in `quiet` and show a tmux alert when an agent in another session asks for approval.

## 0.1.0 - 2026-10-10

### Added

- `canopy-branch` and `canopy-directory` tmux commands (type them at `prefix :`, or run `tmux canopy-branch`) toggle Git branch labels and `quiet`'s directory details, refreshing open sidebars. `@tmux-canopy-directory 'off'` hides the directory details as a setting, and `canopy details branch|directory on|off|toggle` sets either one from a script.
- Hermes Agent (`hermes`) is detected as an agent, including its standard installer, whose launcher runs Hermes as a Python process with no process named `hermes`. It appears in the Agents view, the footer, and the drawer with a `⚕` icon (`@tmux-canopy-icon-hermes` overrides it), as `[process]` until it has a lifecycle adapter.
- Optional `@tmux-canopy-appearance 'quiet'` follows tmux's own order (sessions, windows, panes, each window once) with directories and Git branches as right-aligned details on the highest row that shares them, bold session headings separated by a blank line, one row for single-pane windows, aligned pane names, and dimmed idle shells. It keeps the tree's actions but subdues guides, shortens the header to `Tree · All` with a compact agent count, puts the active pane dot by its name, and moves agent/unread attention to the right edge. The Tree footer becomes key hints. `default` is unchanged; ASCII icons and mono styling still work.
- Optional `@tmux-canopy-git-context 'branch'` displays read-only per-pane Git branches in the Tree, quick switcher, and pane preview. It is off by default, makes at most one branch lookup per repository per tree reload, supports linked worktrees and detached HEAD, and never polls, runs `git status`, or changes a repository. Press `Ctrl-r` after a branch or directory-only change.
- Alerts: `set -g @tmux-canopy-alerts 'desktop'`, `'tmux'`, or `'both'` sends a desktop notification or a tmux message when an agent with a lifecycle adapter needs input, finishes its turn, or is interrupted. `@tmux-canopy-alert-events` adds tmux's own `bell`, `silence`, and `activity` alerts (default `agents`). Off by default. No alert is sent while you are looking at that pane, and Canopy changes no tmux option to provide it. On macOS, clicking a `terminal-notifier` alert brings your terminal forward on that pane, and `osascript` takes over when `terminal-notifier` is not allowed to notify. Each alert names the agent or command, the project, the session and window, and the pane's topic, with the request and its command, how long the turn took, or what the tmux alert means. `@tmux-canopy-alert-sound` adds an optional sound, and `@tmux-canopy-alert-detail 'full'` adds the start of Claude Code's or Codex's last reply, or a pane's last line of output. `canopy alerts test` sends a sample and reports which notifier delivered it, and `canopy doctor` lists the notifiers found.
- Adaptive floating popup mode via `@tmux-canopy-mode 'popup'` or `'auto'`. In popup mode, Canopy displays as an ephemeral floating modal using `tmux display-popup` instead of splitting windows. In `'auto'` mode, Canopy automatically uses a popup when terminal width is below `@tmux-canopy-popup-threshold` (default `100`), or when the window is too narrow for content and sidebar. State (active view, folds, footer, search query) is cached per client and restored across invocations without any permanent background processes. Opening or reopening the popup automatically highlights the active pane and window. Supports closing via `q`, `Esc`, re-toggle, or focus selection (`Enter`).
- GitHub Copilot CLI (`copilot`) and Grok Build (`grok`) are detected as agents and have optional lifecycle adapters: `canopy integration install copilot grok` writes a hooks file Canopy owns into `~/.copilot/hooks/` and `~/.grok/hooks/`. Both report working, needs-input (permission prompts), turn ended, interrupted, and session end. `@tmux-canopy-icon-copilot` and `@tmux-canopy-icon-grok` override their icons.
- Agents run inside a sandbox wrapper (`bwrap`, `firejail`, `sandbox-exec`, `nono`, `fence`, `landrun`, `nsjail`, `minijail0`, `unshare`) are detected; the wrapper is treated like a shell between the pane and the agent.
- Crush (Charm's `crush`) is detected as an agent: it appears in the Agents view, the footer, and the drawer with its own icon (`@tmux-canopy-icon-crush` overrides it). It has no lifecycle adapter yet, because Crush's released hooks cannot report a finished turn or a request for input.
- With agent mode on, a footer at the bottom of the Tree view counts every agent on the server (`Agents ◆1 ▷2`) and reminds you that `n` jumps to the one waiting. Without agent mode, the footer counts your sessions, windows, and panes instead (`◈ 3 sessions  ▣ 8 windows  ▹ 14 panes`), showing visible/total while a tree filter hides some. Press `f` to hide or show it, or set `@tmux-canopy-footer 'off'`. It lives only in the sidebar; your status line is untouched.
- OpenCode's adapter loads in V2 as well as V1. It subscribes to the public event stream and observes prompt, tool, and permission hooks without approving a request or blocking a tool. Reinstall with `canopy integration install opencode` and restart OpenCode.
- Pi and Oh My Pi adapters report tool execution, extension UI prompts as needs-input, and aborted or errored settles as interrupted. Reinstall with `canopy integration install pi` (and `omp`) so the extension file is replaced.
- Cursor Agent (`cursor-agent`) process detection and optional lifecycle adapter for the `agent` CLI via `~/.cursor/hooks.json`.
- `@tmux-canopy-animate` (on by default) adds a moving highlight on visible `WORKING` status words from a cached snapshot (no permanent daemon; inert when off or `mono`).
- `@tmux-canopy-appearance`: `default` groups panes by working directory with folder and application icons, `ascii` is the same layout without glyph-font requirements, and `classic` keeps the older tree for existing setups.
- Tree reload on `after-split-window` so newly created panes appear without waiting for another focus change.
- TPM installation path and a `canopy` command for tmux diagnostics and optional agent integration setup, status, and removal.
- Doctor output lists Canopy-owned tmux bindings, options, hooks, and optional agent integration states.
- Claude Code subagents appear as read-only child lines of their pane with type, status (working, needs input, done), and age; a waiting subagent counts toward attention roll-ups and `n`, and its approval request is attributed to it. Requires reinstalling the Claude integration for the new `SubagentStart`/`SubagentStop` hooks.
- Antigravity (`agy`) subagents spawned via `invoke_subagent` appear as read-only child lines of their pane with their role and status, resolving conversation IDs from on-disk session metadata. Terminating subagents via `manage_subagents` removes them immediately, and fully idle stops transition active subagents to completed before they are pruned on the next prompt.
- Doctor runs a reporter self-test and lists agent processes in tmux panes with the age of their last report, explaining missing reports.
- Detect OpenCode, Gemini CLI, Pi, and Oh My Pi in the Agents view and read-only drawer; distinguish process detection, unverified screen hints, and optional lifecycle reports.
- Optional Claude Code, Gemini CLI, OpenCode, Pi, and Oh My Pi lifecycle adapters with example configurations, pane/process identity checks, and source-aware row labels.
- Reported Codex lifecycle labels on Tree and Agents pane rows, with foreground-command or process-ancestry, pane-PID, and freshness checks; stale reports show unknown.
- A scrollable symbol and color legend on `g`, with responsive layout and explanations for tree markers, pane labels, notifications, and filters.
- Codex and Claude Code read-only preview prototype, toggled with `i` in the existing drawer; it summarizes selected pane metadata and labels possible requests inferred from visible terminal text.
- Optional Codex CLI lifecycle hook reports turn state and approval requests to the drawer, with pane/session checks and stale-report handling.
- The active-location dot stays visible on the nearest collapsed window or session and returns to the pane row when expanded.
- Leaving or returning focus to the sidebar, or pressing `Ctrl-o`, moves the pointer to the current pane or its visible parent without activating a different pane.
- Agents view (`4`) groups panes with detected Codex or Claude processes beneath their sessions and windows, with agent counts on parent rows.
- Tree filters for All, Current session, and Unread, with optional window-name and pane-title filters, native controls, and matching-pane navigation.
- Ctrl-g global quick switcher searches sessions, windows, and panes inside collapsed branches without changing tree state.
- Optional compact rows for single-pane windows via `@tmux-canopy-compact-single-panes`.
- Persistent client-owned sidebar with tree, process, and buffer views.
- Left/right placement, stable slots, live mouse resizing, and width presets.
- Responsive help, shared-directory grouping, colored application icons, and selection highlighting.
- Apache 2.0 license, public installation instructions, and automated release checks.

### Changed

- Default and quiet trees distinguish sessions and windows with object symbols, show window and pane indexes, bold the current window, and honor window folds within directory groups with pane counts and rolled-up attention.
- The mouse wheel now scrolls the Help and Legend popups three lines at a time. Clicks do not run commands, and mouse reporting is restored when the popup closes.
- The README demo is now a shorter real-tmux agent workflow with a smaller sidebar, balanced content panes, and smaller text, plus a walkthrough of browsing, search, previews, Agents view, quiet appearance, and popup mode. Both recordings are reproducible from `docs/demo/record.py` using fictional fixtures.
- Clicking a sidebar row while another pane has focus keeps the clicked row selected, as file-tree sidebars do. Previously the sidebar usually jumped back to the active pane's row. Entering the sidebar from the keyboard still selects the active pane's row.
- The mouse wheel scrolls the sidebar's tree without moving the selection; previously every wheel event moved the selection one row, which made trackpad scrolling race through the list.
- The preview drawer starts hidden. Press `p` to open it. `@tmux-canopy-preview auto` still shows it when the sidebar is tall enough.
- Press `A` in the sidebar to turn agent mode on or off for this client. Tree stays available. `@tmux-canopy-agents` is only the default until a client chooses. Integrations stay installed when the mode is off.
- The Agents tab sits beside Tree (`Tree Agents Proc Buff`) instead of after Buffers.
- Lazygit rows drop the window index, window icon, and `·hook` label. Working and needs-input are a `▷` or `!` at the row edge. The full status remains in the drawer.
- Pi and Oh My Pi are no longer labeled `node` when Node is only the runtime. Other Node processes stay `node`.
- Pi's sidebar icon is π, the mark used on [pi.dev](https://pi.dev/). Oh My Pi uses the same π in yellow, matching the orange accent on its [icon](https://github.com/can1357/oh-my-pi/blob/main/assets/icon.svg).
- Nerd Font agent icons use Codicons where those marks exist: Claude, OpenAI/Codex, Cursor, and Gemini's four-point star. OpenCode stays a code glyph because its logo is a pixel wordmark. Antigravity keeps an orbit glyph.
- Refreshes are faster. With Pi or other Node panes open, a refresh no longer re-reads the process table once per Node pane (about 870 ms down to about 60 ms with three such panes), and every refresh makes fewer tmux calls.
- Moving focus renders the tree once instead of twice, and `Ctrl-o` also refreshes the list as it moves the pointer.
- Resizing or splitting ordinary panes no longer starts a shell; Canopy's hooks check for a sidebar inside tmux first. Bursts of pane-command changes in agent mode share one refresh.
- The `WORKING` animation precomputes its frames, starts far fewer processes per frame, loops without a visible jump, and keeps its position across refreshes.
- Subagent lines in the default appearance use the same marks as their pane: `▷` working (animated) and `!` needs input, with the age at the edge. `classic` keeps the status words.
- In the Buffers view, `x` arms deletion and a second `x` within five seconds deletes the buffer, as for panes, windows, and sessions. The actions menu item is now **Delete (arm)**.
- Unnamed windows and panes show a dimmed placeholder name.
- Sidebar reloads from `cleanup refresh` skip clients mid window-transition so slot creation does not flash a stale tree.
- Antigravity now uses its documented `PreInvocation`, `PostToolUse`, and `Stop` hooks in a named `~/.gemini/config/hooks.json` entry. Reinstalling the integration removes the older unsupported hook entries from Antigravity CLI settings. Its reporter never grants tool permission; verified permission and subagent states are unavailable until Antigravity exposes those events.
- Agent awareness is opt-in through `@tmux-canopy-agents on`; the default sidebar focuses on tmux navigation, processes, and buffers. Agent tabs, controls, labels, scans, and pane-command monitoring are hidden until enabled.
- Show a tmux session glyph instead of the inline dash; retain Unicode, ASCII, and custom-icon fallbacks.
- Bind Codex reports to the live process and refresh expiring reports; accelerate the Agents view process scan on Linux.
- Stabilize multiline sidebar selection coverage with fzf’s local state API.
- Simplified Tree rows with one active marker, emphasized parent names, shorter prefixes, compact counts, adaptive directory labels, and grouping for adjacent panes sharing a directory.
- Added a `minimal` density preset that combines single-pane windows and keeps multi-pane windows to one line per pane.
- Show ordinary pane counts only on collapsed windows, aligned to the right edge; expanded shared-directory groups have no count.
- Notifications use one amber badge beside each affected pane, with counts on collapsed branches and full types in previews.

### Fixed

- On macOS and other systems without `/proc`, Pi and Oh My Pi, which run under `node`, failed Canopy's process check, so their lifecycle reports never showed as verified status, and the Agents view listed them as `node`. A hosted agent is now checked and listed by its kind.
- With Codex 0.159 and later, whose shared `app-server` daemon runs every hook with the `TMUX_PANE` of the pane that started it, a Codex session started in another pane took over that first pane's status. Canopy now routes a daemon-run hook by its session: to the pane already following it, or to the only Codex pane in the session's directory. When two Codex panes share a directory, it reports nothing rather than guess.
- After you approved a Claude Code permission prompt, the pane could stay marked needs input (`!`) until the turn ended. Claude reports each prompt twice, and its second report has no tool name, so it replaced the request with one that the approved tool's completion could not clear.
- Claude Code showed **turn ended** while a `run_in_background` shell or background subagent was still running, because `Stop` fires when the turn ends. Canopy now reads the event's `background_tasks` and keeps the agent **working** until the work finishes.
- A stale agent report (no update for 15 minutes) animated like a working agent; its dim mark now stays still, so only agents reporting work right now move.
- Loading or reloading the plugin took 1.2–1.5 seconds and started about 250 tmux processes; it now reads tmux state once and writes in a few batched calls (about 0.2 seconds, under 10 processes).
- An agent started by an editor or another foreground app, such as an OpenCode or Claude plugin inside Neovim, no longer makes that pane count as an agent pane; agents run from a shell or a runtime like `node` are still found. Hook reports are unaffected.
- Rows with wide characters (CJK, fullwidth forms, emoji) no longer push their right-edge marks, such as fold counts, unread dots, and the current-pane marker, past the sidebar edge.
- Opening the sidebar no longer deletes parked slots in other windows. The split hook was treating the not-yet-tagged dock as "no sidebars" and discarding those slots, so a later visit could not restore the original split ratio.
- A finished background subagent no longer disappears the moment its result is delivered: the turn that delivers it no longer drops its **DONE** line, which now stays until the next prompt at least 30 seconds later.
- A subagent's permission request can no longer be cleared by an unrelated tool completion with the same tool name from the main thread or another subagent.
- Claude Code, Gemini CLI, OpenCode, Pi, and Oh My Pi lifecycle reports were silently dropped after the Codex reporter's helpers changed; `canopy doctor` now exercises every reporter's real report path so such drift fails loudly.
- Native Claude Code installs (`claude.exe`) are recognized as Claude agents on macOS.
- On macOS, hook-reported agent states were ignored on days 1–9 of each month, because `ps` pads single-digit days in process start times and the identity check compared them literally.
- Subagents now appear in the default appearance; they were only drawn in `classic`. Compact density shows a count such as `+2` on the pane row instead.
- Text that merely contains `wrk` or `WORKING`, such as a `~/wrk` directory or a window title, no longer starts or animates the working indicator.
- The animation now requires `python3` rather than checking for `perl`, which it no longer uses.
- Mouse clicks, scrolling, and keys in the sidebar were sometimes ignored while an agent was working: each frame of the `WORKING` animation reloads the list, and fzf drops input that arrives during a reload (about one click in five). While the sidebar has focus, the animation now runs slower and holds still for about two seconds after any input.
- A global `detach-on-destroy on` is honored when the last session ends, so the dock is no longer briefly parked in an unrelated session (which resized its applications). The synchronize-panes toggle likewise reads an inherited global value.
- Right-aligned counts and pane continuation lines align correctly on macOS, whose awk measures UTF-8 text in bytes.
- TPM loads the legacy compatibility entrypoint without applying Canopy twice.
- Sidebar navigation preserves split proportions when a hidden window resizes to the active terminal, preventing content panes from collapsing to one column.
- Slot navigation uses native empty panes, fixing new-window follow failures on macOS caused by `sleep infinity`.
- Buffer names containing separators now retain their exact identity through preview, paste, and deletion.
- Configuration reloads restore obsolete bindings and disabled notification monitors, preserving later user overrides.
- Leaving search restores the full object list.
