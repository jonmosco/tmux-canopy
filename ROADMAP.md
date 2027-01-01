# Canopy implementation roadmap

Canopy 1.0 adopts the native tmux 3.9 sidebar developed in tmux-sideboard.
The initial implementation includes named slots, reversible setup, native
built-ins, Git and task examples and isolated rendered tests. Open items
include additional coverage for features already shipped. Follow [the architecture](ARCHITECTURE.md)
and [contributor guide](AGENTS.md). Ship the native core independently of
agent support. Each stage ends with a testable release criterion.

## 1. Rendered behavior

- [x] Check inactive splits, manual ordering, disabled visibility, client
  modes, wide names, mouse targets and two clients on disposable servers.
- [x] Scroll a right sidebar across 101 windows and verify focus.
- [ ] Compare styled baseline cells, combining glyphs, separators and
  post-scroll mouse targets across differently sized clients.

## 2. Reversible installation and module API

- [x] Save the global template, respect local overrides and intervening
  edits, and test reload, explicit slots, reinstall and repeated unload.
- [x] Ship the [v1 interface](MODULES.md), doctor, standalone providers
  and an example of a third-party module. Test TPM loading.
- [ ] Exercise interrupted installs and incomplete ownership records.

## 3. Theme compatibility

- [x] Implement configurable compact lists, trusted overrides and native
  width comparisons. Cover 9, 19, 20 and 32 columns in rendered tests.
- [x] Run macOS and Linux checks and configure Linux CI with pinned tmux.
- [ ] Expand automated style assertions and test several additional themes.

## Drawer release · Sideboard v0.2.0

- [x] Render a bottom-aligned drawer with theme-aware borders, per-session
  selection, height controls and independent third-party views.
- [x] Exercise clickable arrows, the native menu, popup and key preservation.
- [x] Publish local Git counts and upstream divergence on explicit refresh
  or optional tmux events. Keep terminal previews on demand.

## Drawer providers · Sideboard v0.3.0

- [x] Register executable providers with native row limits, scopes, watches and cleanup.
- [x] Add Tasks, SSH, Agents and System drawers and validate pane jump targets.
- [x] Cover a third-party provider, fake SSH, synthetic Canopy reports and hidden refreshes.
- [ ] Explore opt-in automatic drawer selection and pinning.

## Native views

- [x] Add window alerts, zoom, marks, pins and active pane metadata.
- [x] Support folding, filtering, pinning and keyboard selection without a sidebar pane.
- [x] Exercise native alert changes, rapid keys, closed targets and binding cleanup.
- [ ] Explore independent highlights for clients sharing one session.

## 4. Import legacy Canopy snapshots behind an opt-in

- [ ] Define a synthetic report fixture and adapter contract before choosing
  helper dependencies. Trace actual status strings, timestamp units, process
  birth formats and reporter enablement with the dock absent. Document
  supported legacy Canopy revisions and prerequisites.
- [ ] Build explicit sync for a targeted pane and initial server snapshot.
  Implement identity validation on Linux and macOS. Define freshness limits
  per state from reporter behavior, including long permission waits.
- [ ] Test wrappers, nested processes, reused PIDs, pane respawn, unresolvable
  ancestry, missing fields, partial writes, clock skew and stale reports.
  Verify malicious text never reaches styles, commands or diagnostics.

**Exit** — A valid fixture yields normalized state. Invalid input leaves
manual badges untouched. With agents disabled there are no adapter calls.
Sync works without starting legacy Canopy or modifying its settings.

## 5. Reduce and publish lifecycle state

- [ ] Build a pure reducer with a fake clock. Cover start, working, question,
  approval, interruption, resolution, completion, resume and exit. Preserve
  pending age across duplicate updates. Reject late events from old turns.
- [ ] Replay concurrent children, mirrored requests, out-of-order stops,
  malformed records and the eight-child bound. Track unread completion
  independently. Test acknowledgement racing a newer completion.
- [ ] Publish pane state and window signals in owned options. Add opt-in
  session counts. Test linked and grouped sessions, pane moves, unlinking
  and closing the last waiting pane. Compare results with a full rebuild.

**Exit** — Replaying a snapshot makes zero redundant writes. A waiting
child wins over parent activity and counts once per containing session.

## 6. Prove event delivery and cleanup

- [ ] Instrument one real lifecycle transition using disposable settings.
  Identify a reliable post-commit signal. If none exists, ship explicit
  sync only and document the missing integration.
- [ ] Add verified lifecycle and topology triggers with individually owned
  hook entries. Bootstrap on enable, coalesce bursts and recover abandoned
  locks. Test parallel reporters, reload during writes and recursion.
- [ ] Verify expiry with no further provider event, replacement before a
  deadline, multiple clients and disabled periodic status refresh. Document
  observed latency and any redraw limitation.
- [ ] Remove owned hooks, deadlines and projections on disable. Ensure late
  workers cannot republish. Measure idle work and writes per event burst.

**Exit** — Advertise live updates only after a real report changes visible
cells and stale signals clear without polling or a duplicate provider hook.

## 7. Navigate attention

- [ ] Expose an unbound command for the oldest pending request. Keep
  interruptions separately selectable. Exclude unread completions.
- [ ] Add optional next/wrap behavior after deduplication. Test equal waits,
  multiple links, current target, empty queue, detached caller and a pane
  disappearing between selection and dispatch.
- [ ] Run two-client tests with independent and shared sessions. Verify the
  invoking client reaches the intended pane and document shared focus effects.

**Exit** — One action reaches the oldest live request from another window.
No action acknowledges input, sends keystrokes or switches an unrelated client.

## 8. Optional extensions

- [ ] Only after navigation is reliable, evaluate an on-demand native menu
  for the attention queue, a metadata-only inspector and a completion inbox.
  Reuse the reducer and revalidate every selection.
- [ ] Document opt-in traditional status-line fragments using the same
  projections. Test that enabling them leaves existing theme options intact.

**Exit** — Each extension can be omitted independently. The native sidebar
remains fully usable with every extension disabled.
