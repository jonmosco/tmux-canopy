# Canopy architecture

## Current boundary

The TPM entry point probes the global session format and tracks the original
and installed strings. `lib/modules.sh` compiles ordered slots from native
built-ins and external format references. `lib/format.sh` inserts them into
window and session ranges and optionally around the list. The default
manual pane loop includes inactive splits. The [module guide](MODULES.md)
documents the interface. The Git and task providers are independent examples.

When views are enabled, `lib/views.sh` generates native list rows and an
ordered sequence of target IDs from the same tmux loops and filters.
A key press resolves the cursor against fresh IDs under a session lock.
Only selection and jumping change focus. Each client enters the `canopy`
key table independently. The session owns the displayed view and cursor,
and window options hold folds and window pins. Theme mode expands the
saved decorated template. Both branches share drawer measurement and slots.

An explicit `@canopy_palette` selects a shared native tree in
`lib/palettes.sh`. Its range rows also render filtered views. The installer
tracks the original and installed global `side-status-style` separately
so switching to `inherit` or unloading preserves later style edits.

With the default `inherit` setting, `lib/view-theme.sh` recognizes the slot-aware Dracula
layout by its toolbar, heading, scroll markers and complete range rows.
It reuses the flat window and pane rows and the session rows as trusted
tmux formats. Canopy supplies pin and fold glyphs and moves list focus
independently of the theme's active colors. Incomplete matches use the
portable renderer. Reloading rebuilds open views without selecting a target.

With `@canopy_mouse` enabled, `lib/mouse.sh` splits row targets at
alignment changes. Right-aligned padding fills the clickable gap without
moving badges. Session and window targets and active-window pane targets
remain native. Inactive-window pane rows carry a namespaced pane ID because
tmux resolves native pane clicks against the current window. The left-click
binding checks that ID before passing it to tmux’s command parser. It never
uses row text. Reload and unload preserve user bindings.

Optional prompts in `lib/prompts.sh` prepend client-specific rows to the
tree before measuring drawer and footer placement. The editing table uses
native tmux option updates per key. Opening and submitting use stable
window, session or pane IDs. Rename operations pass literal names as argv.
`conf/prompts.conf` contains the opt-in prefix bindings.

The rendered suite covers actual cells, clicks, copy mode, client counts
and external providers. Width policies, automatic agent awareness and
attention navigation remain design work.

## Drawer rendering

`lib/drawer.sh` composes the active pane, Git, preview and external views.
The format counts native line breaks, excludes scroll markers and repeats
blank rows outside the scrolling range. tmux evaluates this per client
when the drawer is open. Custom templates using literal newlines can
select tree placement. The row budget and selection are session-local.

The primary drawer comes first, followed by configured pins in order,
excluding the primary. Each section uses its existing render option.
`drawer_gate` computes the height required for each section, counting the
primary once and reserving six rows for navigation. Rendering, explicit
pin collection and monitor targets use the same per-client calculation.
Only the primary header exposes controls and determines row jump targets.

`lib/controls.sh` registers only unoccupied keys and compares each current
binding with its saved definition before removal. Git owns its optional
indexed hooks and stores metadata on the source pane. The drawer reads that
metadata only while the pane directory matches. A popup uses tmux's
temporary display-popup and a local pager.

### Provider lifecycle

`lib/providers.sh` validates executable descriptors before installing
drawer formats. Each drawer has a separate render option to keep long
templates below tmux's message size limit. Only trusted formats get
recursive expansion. Collectors publish plain text, optionally preceded
by a pane ID. The core keeps target IDs separate, checks them against
the session on selection and skips writes for unchanged snapshots.

The optional Agents collector reads the pane fields used by legacy Canopy
revision `172ce40`. It validates the pane PID, walks process ancestry
and compares Linux start ticks or macOS process start strings. Its
24-hour snapshot cutoff and eight-child display limit are conservative
first steps. The full lifecycle reducer and attention queue remain planned.

### Optional timed updates

`lib/refresh.sh` installs one named native `set-hook -B` monitor per
enabled view. It matches attached clients to sessions, checks the selected
view, pins and available height, and returns visible target IDs with an optional
time bucket and provider watch value. Hidden views return an empty string. Only changed, nonempty values dispatch
work. The handler rechecks visibility and deduplicates linked Git panes.
Preview rechecks its session and pane before replacing changed rows.
The monitor runs inside tmux independently of redraws. No external
scheduler or persistent process is required. Reload replaces subscriptions.
Disabling an interval preserves any provider watch. Unloading removes owned monitors.

## Native rendering contract

Source baseline in `~/repos/tmux` at `2e7a5911` (3.9-rc environment)

- `options-table.c` defines the session-scoped format. The default switches
  between single and multiple sessions. With several sessions it lists
  session headers and expands windows for the client's session. Both normal
  and current window branches carry window ranges. The current row sets
  list focus. Insert inside these ranges, preserving indices, flags,
  styles, list markers, line breaks and the focus token.
- `status.c` expands the format per client, caches the expanded string and
  draws into a bounded screen. A separator can consume a column. A configured
  width is a hint for badge density. Leave actual clipping and resizing to
  tmux. Never rewrite a shared format on one client's resize.
- `screen-redraw.c`, `server-client.c` and `key-bindings.c` handle placement,
  mouse routing and SideStatus bindings. A badge remains part of its window
  target. Clicking it must retain the user's existing action.

## Proposed components

See [the module API](MODULES.md) for extension options, slot ownership
and examples of independently distributed features.

| Component | Reads | Produces |
| --- | --- | --- |
| Setup and format composer | Capability, global template, opt-in settings | One decorated template and an ownership record |
| Manual renderer | Pane-local `@canopy_badge` | Existing pane-order symbols |
| Optional adapter | Committed lifecycle snapshot, live pane and process identity | Validated events keyed by server and pane ID |
| Reducer | Events, snapshot time and acknowledgements | Pane state, window priority and distinct session counts |
| Publisher | Changed projections | Owned tmux options with bounded symbols or integers |
| Attention command | Invoking client, fresh state and window links | One validated target or a no-op |

### Setup and theme coexistence

Keep the literal fallback for compatibility. Offer an explicit marker
`#{@canopy_slot}` in a window context that takes precedence over fallback.
Replace markers in the original template in one pass. A custom session
override remains user-owned. Store original and installed strings separately
on the server. On reload compare against the installed string, rebuilding
from the original only when still owned. On mismatch leave the new theme
intact and offer explicit reinstallation. Restore only on an exact match.
Never evaluate a saved template through a shell.

Inherit row style and use plain symbols with ASCII alternatives. Leave
manual output intact. Add a separate optional window signal before manual
badges, with a compact single symbol at narrow widths and bounded counts
when space permits. Select density with native format conditions. Session
totals require a session context and their own explicit slot. Never rename
windows, set borders or enable side-status on the user's behalf.

### Lifecycle input and freshness

[Legacy Canopy reference](https://github.com/jonmosco/tmux-canopy/tree/172ce40e8348fba0917cfec54071f42fd55d6b31)

- `lib/agent_kinds.py` and `lib/agent_reporting.py` distinguish wrappers,
  process ancestry and nested agents. A foreground command alone cannot
  establish a request. Match the reported pane PID to the live root, verify
  agent ancestry, kind, PID and birth identity, and reject dead panes,
  unsupported identities, malformed, future or expired records.
- `lib/agent-hook.py` and `lib/codex-hook.py` translate provider lifecycles.
  Read existing pane options under `@tmux_canopy_agent_` only when enabled.
  Allowlist source, session, turn, pane_pid, process_pid, process_birth,
  status, since, updated, request_agent and subagents. Treat identifiers
  as opaque. Discard tool text and labels. Never read prompts or replies.
- `lib/subagent_state.py` bounds the child list at eight. Parse its
  semicolon-separated records of ID, label, state, timestamp and tool.
  Merge by child ID within the parent generation. A mirrored parent request
  and its requesting child represent one waiting pane. A child stop removes
  only that child. Parent replacement invalidates all children.

Start with an explicit sync command for existing reports. Legacy Canopy's
`scripts/agent-refresh` reloads its own views. Reading pane options alone
provides no reliable post-write notification. Prove a producer callback
after a complete write or another verified tmux event before enabling live
sync. Never call legacy Canopy's launcher or install a second provider hook chain.

Serialize updates per server, reread the latest snapshot after acquiring
ownership and reject obsolete generations. Coalesce bursts, publish changed
values only and ignore self-generated writes. Use native option redraw where
sufficient. Verify refresh on all affected clients. On topology events
reconcile links and remove orphaned projections. For expiry use a bounded
one-shot deadline with generation recheck. If unavailable, suppress expired
output via native time checks on redraw and revalidate on every action.
No guarantee of instant process-exit detection without a corresponding event.

### Attention and completion

Rank validated needs-input above interrupted, working and quiet states.
Use the earliest unresolved request time, independent of subsequent activity.
A matching resolution clears that request. Focus alone cannot resolve it.
Keep unread completion as a separate flag keyed by pane generation and turn.
Only an observed completion creates it. Explicit acknowledgement clears that
version alone. Start with shared server-wide acknowledgement semantics.

Reduce children to one pane, panes to a window, then distinct pane IDs per
session. A linked window contributes once in each containing session and
once across the server. Keep link destinations separate from state.

Legacy Canopy's `scripts/tree-source` and `scripts/jump-agent` illustrate waiting
order, deduplication and cycling. Capture the invoking client explicitly.
Sort requests by oldest first, breaking ties by numeric pane ID. Prefer a
link in the client's current session, then lowest session ID. Recheck the
link, request and client before targeting the session, window and pane.
Skip vanished targets. Scope switch-client to the caller. Window selection
is shared within a session and active pane selection within a window, so
clients sharing those objects can observe focus changes.

## External design references

| Project | Decision for Canopy |
| --- | --- |
| [tmux-agent-pulse](https://github.com/jerriclynsjohn/tmux-agent-pulse) | Borrow live-identity checks, window priority and ownership-aware removal. Avoid its ticker. |
| [tmux-attention](https://github.com/cengebretson/tmux-attention) | Its delayed clearing rechecks the marker. Apply that guard to acknowledgement and expiry while keeping requests sticky. |
| [tmux-agent-indicator](https://github.com/accessd/tmux-agent-indicator) | Adapt configurable session dots and inherited colors to optional native header counts. Leave borders untouched. |
| [tmux-agent-status](https://github.com/samleeney/tmux-agent-status) | Test start, resume, tool activity and stop as separate events. Keep provider details behind adapters. |
| [tmux-claude-status](https://github.com/grrowl/tmux-claude-status) | Preserve existing titles and prefix small signals. Skip forced pane title bars and configuration editing. |
