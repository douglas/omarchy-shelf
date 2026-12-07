# Shelf

Live thumbnails of the windows you minimized in Omarchy (SUPER+M), on the
focused monitor. Click one to bring it back to the workspace you're on.

Omarchy's dock is the only built-in way back to a minimized window, and it
shows no previews. Shelf is a small shell plugin, written in QML, that talks to
Hyprland only through its public IPC.

## Install

```bash
omarchy plugin add https://github.com/douglas/omarchy-shelf.git --enable
```

Then bind a key to open it. In `~/.config/hypr/bindings.lua`:

```lua
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Minimized windows (Shelf)", hl.dsp.global("shelf:toggle"))
```

SUPER+SHIFT+M opens Music in Omarchy by default; the `unbind` replaces it.

## Use

- **Mouse:** click a thumbnail to bring that window back. Click outside the
  card to close.
- **Keyboard:** arrow keys (or h/j/k/l) and Tab pick a window, Enter brings it
  back, 1-9 bring back that window directly, Escape closes.

The most recently used window comes first.

## Scripting

`omarchy-shell shelf <toggle|open|close|isOpen|debug>`.

## Tests

```bash
bun test
```
