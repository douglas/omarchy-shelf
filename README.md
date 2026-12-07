# Shelf

Live thumbnails of the windows you minimized in Omarchy (SUPER+M), on the
focused monitor. Click one to bring it back to the workspace you're on.

![Shelf showing three minimized windows](preview.png)

Omarchy's dock is the only built-in way back to a minimized window, and it
shows no previews. Shelf is a small shell plugin, written in QML, that talks to
Hyprland only through its public IPC. It is built like Omarchy's own Emojis
overlay and loads only while it is open.

## Install

```bash
omarchy plugin add https://github.com/douglas/omarchy-shelf.git --enable
```

Then bind a key to open it. In `~/.config/hypr/bindings.lua`:

```lua
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Minimized windows (Shelf)", { panel = "io.github.douglas.shelf" })
```

SUPER+SHIFT+M opens Music in Omarchy by default; the `unbind` replaces it.

Shelf needs nothing beyond Omarchy itself: no extra packages, no network
access, and it runs no commands. It works with Omarchy's own minimize
(SUPER+M) and never changes your configuration.

## Remove

```bash
omarchy plugin remove io.github.douglas.shelf
```

Then delete the two SUPER+SHIFT+M lines from `~/.config/hypr/bindings.lua`.

## Use

- **Mouse:** click a thumbnail to bring that window back. Click outside the
  card to close.
- **Keyboard:** arrow keys pick a window, Enter brings it back, 1-9 bring back
  that window directly, Escape closes.

The most recently used window comes first.

## Scripting

`omarchy-shell shell toggle io.github.douglas.shelf` opens or closes it.

## Tests

```bash
bun test
```
