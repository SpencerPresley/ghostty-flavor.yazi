# ghostty-flavor.yazi

Make [yazi](https://yazi-rs.github.io/) match your active
[Ghostty](https://ghostty.org/) theme — applied **live at launch**, no flavor
files, no restart-twice lag. Change your Ghostty theme and the next yazi you
open simply matches it. All ~450 built-in Ghostty themes and any custom theme
work, because the plugin reads the *resolved* config from Ghostty itself.

## Why

Yazi's default theme follows your terminal's ANSI palette, which gets you most
of the way — but two things don't follow it:

1. **Code-preview highlighting** uses syntect's built-in default theme, which
   ignores your palette entirely.
2. **Hover indicators** use reverse-video: the hovered row becomes a solid
   block of its own text color — a neon bar on any theme with a loud blue slot.

Hand-made flavors fix this for a handful of popular themes. This plugin fixes
it for whatever theme is actually active.

## Install

```bash
ya pkg add SpencerPresley/ghostty-flavor
```

`~/.config/yazi/init.lua`:

```lua
require("ghostty-flavor"):setup()
-- or, if ghostty isn't on PATH / in /Applications:
-- require("ghostty-flavor"):setup({ ghostty = "/path/to/ghostty" })
```

`~/.config/yazi/theme.toml` — one static line for code-preview highlighting
(see "How it works" for why this one thing can't be fully automatic):

```toml
[mgr]
syntect_theme = "~/.cache/yazi-ghostty-flavor/tmtheme.xml"
```

Optional — re-sync a running yazi, in `~/.config/yazi/keymap.toml`:

```toml
[[mgr.prepend_keymap]]
on = "<F5>"
run = "plugin ghostty-flavor"
desc = "Re-sync theme from Ghostty"
```

## How it works

At startup, `setup()` runs `ghostty +show-config` — the resolved config, with
the active theme's palette already applied by Ghostty (built-in themes, custom
themes in `~/.config/ghostty/themes`, includes: all handled). It then:

- applies the palette **directly to yazi's live theme object** (`th`): hover
  bars, mode pills, tabs, borders, find highlights. This takes effect in the
  current launch — verified empirically, not assumed.
- regenerates `~/.cache/yazi-ghostty-flavor/tmtheme.xml`, a TextMate theme
  built from your actual 16 colors, for syntect code previews. The async
  preview machinery doesn't see runtime `th` mutations (also verified), which
  is why previews need the one static `syntect_theme` line — the *path* never
  changes, the plugin keeps the *contents* fresh. The file is written before
  the first preview renders, so a fresh install with no cache works on the
  first launch.

Only the spots that ignore the terminal palette (or follow it badly) are
touched; everything yazi's preset already gets right is left alone.

Startup cost: one `ghostty +show-config` spawn, measured at ~15–20 ms.

## Requirements

- Ghostty on `$PATH` or at `/Applications/Ghostty.app` (macOS, Linux)
- A reasonably recent yazi (developed against 26.5)

## tmux note

If yazi renders **colorless** inside tmux, the pane environment is missing
`COLORTERM`:

```tmux
set -ga update-environment COLORTERM
```

## Development

`main.lua` is runtime wiring only; `palette.lua` (config parsing) and
`tmtheme.lua` (TextMate-theme rendering) are pure Lua with no yazi globals,
and `theme.lua` holds the live `th` styling. The pure modules are tested with
plain Lua — no yazi needed:

```bash
lua tests/run.lua
```

## Sibling project

Prefer generated *flavor files* and a file-watcher over a runtime plugin —
e.g. to keep yazi config fully static? That's the CLI sibling:
[ghostty-yazi-flavor](https://github.com/SpencerPresley/ghostty-yazi-flavor)
(`uv tool install ghostty-yazi-flavor`), which also ships
`install-watcher` (launchd / systemd) for regeneration on config changes.

## License

MIT
