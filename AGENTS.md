# Working on tmux-sideboard

Read [README.md](README.md) for shipped behavior, [ARCHITECTURE.md](ARCHITECTURE.md)
for design decisions and [ROADMAP.md](ROADMAP.md) for sequencing. Keep planned
features out of installation instructions until they work.

## Scope

- Enhance the native tmux 3.9 side-status tree. Let tmux own geometry, scrolling,
  focus, hit testing, menus and mouse bindings. Never allocate a sidebar pane.
- Keep manual badges useful with Bash and tmux alone. No fzf, daemon,
  polling loop, process scan on redraw or shell job embedded in a badge.
- Probe capabilities. Preserve user formats, local overrides, styles and key
  tables. Make reloads idempotent and remove only changes we still own.
- Keep agent features off by default. Treat external reports as untrusted data.
  Never execute report text, embed it in formats or log conversation content.
  Do not install provider hooks or change another plugin's options.
- Separate format composition, report adapters, state reduction and navigation.
  Add a module when a milestone needs it. Keep the TPM entry point small.

## Verification

Run `bash tests/smoke.sh` from the checkout and `git diff --check`.
Syntax-check changed Bash scripts with `bash -n` individually. Add regression
coverage for each behavior change. Record the tested tmux build and distinguish
format expansion from rendered evidence.

Use disposable tmux servers only. Clear inherited TMUX and TMUX_PANE, isolate
sockets, load /dev/null and trap cleanup for those servers. Never test against
the developer's sessions or real agent settings. Use synthetic lifecycle data.
The sibling checkouts in the architecture notes are research references only.
