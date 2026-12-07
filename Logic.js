.pragma library

// Omarchy's minimize (SUPER+M) moves a window to this special workspace, and
// the dock brings it back.
var MINIMIZED_WORKSPACE = "special:minimized"

function isAddress(value) {
  return /^0x[0-9a-f]+$/i.test(String(value || ""))
}

// The minimized windows among Hyprland's toplevels, most recently used first.
// Each entry of `toplevels` is { ipc, wayland } where ipc is the window's
// hyprctl clients object.
function minimizedWindows(toplevels) {
  var out = []
  for (var i = 0; i < toplevels.length; i++) {
    var t = toplevels[i]
    var ipc = t && t.ipc
    if (!ipc || !ipc.workspace || ipc.workspace.name !== MINIMIZED_WORKSPACE) continue
    if (!isAddress(ipc.address)) continue
    var size = ipc.size || [0, 0]
    out.push({
      address: ipc.address,
      title: String(ipc.title || "").slice(0, 200),
      appClass: String(ipc["class"] || "").slice(0, 200),
      width: Math.max(1, size[0] || 1),
      height: Math.max(1, size[1] || 1),
      focusHistory: typeof ipc.focusHistoryID === "number" ? ipc.focusHistoryID : 1e9,
      toplevel: t.wayland || null
    })
  }
  out.sort(function(a, b) { return a.focusHistory - b.focusHistory })
  return out
}

// Columns for `count` tiles: a near-square grid, at most `maxCols` wide.
function columnsFor(count, maxCols) {
  if (count <= 0) return 1
  return Math.max(1, Math.min(maxCols, Math.ceil(Math.sqrt(count))))
}

// A thumbnail size that keeps the window's shape inside a box.
function fitBox(width, height, boxW, boxH) {
  var scale = Math.min(boxW / width, boxH / height)
  return { w: Math.round(width * scale), h: Math.round(height * scale) }
}

// The selection after an arrow key: moves within a grid of `count` tiles
// laid out `cols` wide, and stays put at the edges.
function moveSelection(index, direction, count, cols) {
  if (count <= 0) return -1
  var next = index
  if (direction === "left") next = index - 1
  else if (direction === "right") next = index + 1
  else if (direction === "up") next = index - cols
  else if (direction === "down") next = index + cols
  else if (direction === "next") next = (index + 1) % count
  else if (direction === "prev") next = (index - 1 + count) % count
  if (next < 0 || next >= count) return index
  return next
}

// Hyprland Lua dispatches that bring a window back to workspace `workspaceId`
// and focus it, as Omarchy's dock does.
function restoreDispatches(address, workspaceId) {
  if (!isAddress(address) || !(workspaceId >= 1)) return []
  var target = "window = \"address:" + address + "\""
  return [
    "hl.dsp.window.move({ workspace = \"" + workspaceId + "\", " + target + " })",
    "hl.dsp.focus({ " + target + " })",
    "hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })"
  ]
}
