# Canopy demo storyboard and review

## README and landing page loop

`uv run --with pillow python docs/demo/record.py --hero` regenerates
`docs/assets/canopy-hero.gif` and its still `canopy-hero.png` using the recording tools below.
It records a 100-column tmux workspace with Canopy docked at 25 columns, one quarter of the screen.
The loop opens with the dock already visible, splits the pane with prefix `%` and `"`, runs
`git status -sb` and `npm test`, starts a Claude Code agent with `claude`, cycles content layouts
with prefix Space, moves between panes with prefix arrows, opens a second window with prefix `c`
and switches windows with prefix `n` / `p`, then jumps to the waiting agent with prefix Left, `n`.
The preview drawer is enabled at the bottom quarter of the sidebar (`@tmux-canopy-preview-height 25%`)
and switched to the Agent inspector with `i`, so the waiting agent's status and request stay visible
while the tree scrolls. The still is the final held frame: three panes, tests passing, Claude Code
waiting on `make test`, and the Agent inspector in the bottom drawer. Open `docs/index.html` to
review the loop or choose Still. The page defaults to Still when the browser requests reduced motion.

The recorder is [`record.py`](record.py), not a mockup. It builds fictional projects and agent events on a private tmux server and records an attached client; it never records your real sessions. Keys are checked against `scripts/ui-options.sh` (`j/k`, `h/l`, `/`, `p`, `4`, `n`) and the plugin and tmux bindings (`prefix + T`, `prefix + %`, `prefix + "`, `prefix + Space`, `prefix + arrows`, `prefix + c`, `prefix + n/p`, `prefix + Left`). Keep the scenes tied to those bindings when they change.

## tmux workflow (`--demo preview`, ~26 seconds)

The preview uses a 100-column terminal with the Canopy dock at 25 columns. It starts from one
interactive tmux pane and builds the workspace live. The `--hero` loop is the same recording
trimmed to the split beat onward; the preview still defaults to the final held frame.

| Beat | On screen | Evidence to review |
|---|---|---|
| Open | A single pane at `~/acme-api`; `prefix T` docks Canopy at one quarter width, then `i` shows the Agent inspector in the bottom quarter of the sidebar | Sidebar shows the session, `0:main`, its sole shell pane, and the preview drawer at the bottom; no extra setup windows. |
| Split | `Enter` focuses the pane, `git status -sb` runs, then `prefix %` splits vertically; `npm test` runs in the new pane, then `prefix "` splits horizontally and `claude` starts a demo agent | Three panes appear in order; the sidebar updates to `1:bash`, `2:bash`, `3:claude`; the agent transcript and test output fit their panes. |
| Agent state | Agent hooks report session start and a prompt, so `3:claude` shows the working badge | Sidebar header counts the live agent; the dock remains on the left while the agent pane runs. |
| Layout | `prefix Space` cycles content layouts three times | Pane arrangements change while the 25-column dock and sidebar stay fixed. |
| Move | Prefix arrows move focus between panes; `prefix c` opens a second window, `git log --oneline -4` runs, and `prefix n` / `prefix p` switch windows | The sidebar follows the active window and keeps the main window's three panes visible in the tree. |
| Jump to attention | A permission request arrives for `make test` while the logs window is focused; `prefix Left` focuses the dock, then `n` jumps back to the waiting agent | Final frame holds on the main window with `3:claude !` and `make test…` in the sidebar, the Agent inspector showing Needs input and `make test` in the bottom quarter drawer, and Claude Code waiting in its pane. |

## README tour (~41 seconds)

`python3 docs/demo/record.py --demo tour` records the workspace tour (100 columns wide, since GitHub scales the GIF to about 830 px and text size on the page follows the column count, not agg's font size; rendered at 1.25x, and `--speed 1` plays it at real time): a fuller workspace (four sessions, multi-pane windows, three agents and two subagents) with agent mode starting off. The agents report their state before recording, so pressing `A` reveals them all at once.

| Beat | On screen | Evidence to review |
|---|---|---|
| Dock | `prefix T` opens Canopy beside Neovim; the whole tree is expanded | Sessions `acme-api`, `acme-web`, `billing`, `notes`, with multi-pane `server` and `ui` windows nested under their windows. |
| Walk | `j` x6, `k` x3 | Selection moves one row per key at a readable pace. |
| Jump | `Enter` on `ui`, `release`, then `editor` | The content area changes each time and the sidebar stays docked; the status line follows. |
| Mouse | Clicks on the `1:api`, `3:release` and `0:editor` tabs of the status line | Real SGR mouse reports sent to the recorded client. The tab highlight, the content area and the tree all move together; the pointer itself is not drawn, so the caption says what is being clicked. |
| Fold | `h`, `l`, `H`, `L` | One session folds with its `[2w]` roll-up, then all fold and unfold. |
| Agent mode | `A` on, off, on | `A enable agents` becomes `◆1 ▷3 ○1`, subagents hang off `1:api` with `├`/`└`, and the OpenCode question shows beneath `1:cache`. |
| Inspect | `i` on `1:cache`, then `p` | The inspector shows the question and `2 changed (+15 -3)`. |

The driver moves the selection with a `goto` helper that reads the real sidebar, so a changed row layout fails the recording instead of producing a wrong take. After `Enter` it returns focus to the sidebar with `select-pane`, which is not shown in the captions.

## Longer walkthrough

Open the Tree; browse and fold with `j/k/h/l`; search with `/`, clear search, and open the preview with `p`; watch the API subagents appear; use `4` for Agents view; show the web agent's request and `n` jump; close the sidebar and reopen Canopy in popup mode. Each new view should remain onscreen long enough to read at README width. If a key starts acting differently, change the storyboard *and* the driver rather than publishing the wrong view.

## Rehearse, record, verify, publish

```bash
python3 docs/demo/record.py --smoke                         # same actions in an attached pty; no GIF
python3 docs/demo/record.py --output /tmp/canopy-demo-review
python3 docs/demo/verify.py /tmp/canopy-demo-review/*.gif --output /tmp/canopy-demo-frames
```

The `--smoke` and recording paths assert real milestones (Tree, subagents, request, cross-session jump, Agents view and popup). The verifier **coalesces** every GIF frame before producing numbered contact sheets; plain GIF frame extraction contains partial frames. Read **every** contact-sheet tile, and open its full-size `frame-NNN.png` whenever text or a transition is ambiguous. Also inspect both GIFs at the README's displayed width, the preview still, and `.cast` files for paths, project names, secrets, shell errors or unexpected content. The recorder blocks known absolute home/project/fixture paths but cannot judge whether fictional-looking text is safe to publish.

Only after review, copy the GIFs and still image to `docs/assets/` and update the README cache-busting `?v=` number. Keep `.cast` files out of git (see `.gitignore`); they are reproducible intermediate artifacts. The README preview is clipped after the attached sidebar has painted, and the ending is held on a useful view; a blank start, sustained half-drawn view, wrong scene or detach frame is a failed take. Brief partial frames during a real tmux popup opening are expected; check their duration before accepting them.

Recording requires tmux, fzf, asciinema 3, agg and Python 3 (plus `gsleep` on macOS); the verifier needs ImageMagick's `magick` command. These are **development tools only**, not dependencies for Canopy users.
