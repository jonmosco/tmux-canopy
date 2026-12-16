# Canopy demo storyboard and review

## README and landing page loop

`uv run --with pillow python docs/demo/record.py --hero` regenerates
`docs/assets/canopy-hero.gif` and its still `canopy-hero.png` using the recording tools below. The active pane
shows a fictional Claude Code transcript while the real dock inspects an
OpenCode question in a different session. Check that the question appears
both under the selected window and in the inspector. The loop shows `>` opening
the reply prompt, typing “Use Redis for shared sessions”, and OpenCode returning
to Working. Open `docs/index.html` to review the loop or choose Still. The
page defaults to Still when the browser requests reduced motion.

The recorder is [`record.py`](record.py), not a mockup. It builds fictional projects and agent events on a private tmux server and records an attached client; it never records your real sessions. Keys are checked against `scripts/ui-options.sh` (`j/k`, `h/l`, `/`, `p`, `4`, `n`) and the plugin toggle (`prefix + T` in `tmux-canopy.tmux`). Keep the scenes tied to those bindings when they change.

## Agent workflow (`--demo preview`, ~18 seconds)

| Beat | On screen | Evidence to review |
|---|---|---|
| Open | Neovim open on `src/auth/login.ts` in `acme-api`; `prefix T` docks Canopy beside it with 3 agents (`Claude Code`, `OpenCode`, `Codex`) working across sessions | Frame 1 shows a real editor workspace, not a blank shell; Canopy docks cleanly on the left without cramping Neovim. |
| Subagents | `Explore` and `Plan` subagents appear under `acme-api`'s Claude window | Subagent rows indent beneath `1:api · claude`; green `●` stays pinned to `0:editor · nvim`. |
| Question & Inspector | OpenCode asks `Use Redis or memory cache?` (`!`). Select `acme-web`'s cache window with `j`, then press `i`. | Inspector shows `! Needs input · question`, the plugin report age, `⎇ redis` change counts, and the full question. |
| Inline reply (`>`) | `>` sends `Use Redis for shared sessions` to `acme-web:0.0` | Right pane never leaves Neovim; `acme-web` flips from `!` back to `▷` (`Working · edit`). |
| Attention jump (`n`) | `billing`'s Codex requests `pytest tests/webhooks.py` (`!`); `n` jumps across sessions to `billing` | Active session switches to `billing` showing the approval prompt; final frame holds on the live UI, never a detach screen. |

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
