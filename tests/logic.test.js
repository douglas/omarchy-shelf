import { expect, test } from "bun:test"
import { readFileSync } from "node:fs"

// Logic.js is a QML JavaScript library: drop its .pragma line and expose every
// top-level function.
const source = readFileSync(new URL("../Logic.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const names = [...source.matchAll(/^function (\w+)\(/gm)].map(m => m[1])
const L = new Function(`${source}; return { ${names.join(", ")} }`)()

const win = (address, workspace, focusHistoryID, extra = {}) =>
  ({ ipc: { address, workspace: { name: workspace }, focusHistoryID, size: [1600, 900], title: "t", class: "c", ...extra }, wayland: {} })

test("every Logic.js function is called in a test", () => {
  const tests = readFileSync(new URL(import.meta.url), "utf8")
  expect(names.filter(name => !tests.includes(`L.${name}(`))).toEqual([])
})

test("isAddress accepts hex addresses only", () => {
  expect(L.isAddress("0x55d1a2")).toBe(true)
  expect(L.isAddress("55d1a2")).toBe(false)
  expect(L.isAddress("0x1\" }) hl.exec(\"x")).toBe(false)
})

test("minimizedWindows keeps only minimized windows, most recent first", () => {
  const out = L.minimizedWindows([
    win("0xa", "special:minimized", 5),
    win("0xb", "1", 0),
    win("0xc", "special:minimized", 2),
    win("bad", "special:minimized", 1),
    { ipc: null }
  ])
  expect(out.map(w => w.address)).toEqual(["0xc", "0xa"])
})

test("minimizedWindows keeps markup-shaped titles as plain strings, bounded", () => {
  const [w] = L.minimizedWindows([win("0xa", "special:minimized", 0, { title: "<img src=x>" + "a".repeat(500) })])
  expect(w.title.startsWith("<img src=x>")).toBe(true)
  expect(w.title.length).toBe(200)
})

test("columnsFor makes a near-square grid capped at maxCols", () => {
  expect(L.columnsFor(0, 4)).toBe(1)
  expect(L.columnsFor(1, 4)).toBe(1)
  expect(L.columnsFor(4, 4)).toBe(2)
  expect(L.columnsFor(5, 4)).toBe(3)
  expect(L.columnsFor(30, 4)).toBe(4)
})

test("fitBox keeps the window's shape", () => {
  expect(L.fitBox(1600, 900, 320, 200)).toEqual({ w: 320, h: 180 })
  expect(L.fitBox(900, 1600, 320, 200)).toEqual({ w: 113, h: 200 })
})

test("moveSelection stays inside the grid and wraps for next/prev", () => {
  expect(L.moveSelection(0, "left", 5, 3)).toBe(0)
  expect(L.moveSelection(0, "right", 5, 3)).toBe(1)
  expect(L.moveSelection(1, "down", 5, 3)).toBe(4)
  expect(L.moveSelection(2, "down", 5, 3)).toBe(2)
  expect(L.moveSelection(4, "next", 5, 3)).toBe(0)
  expect(L.moveSelection(0, "prev", 5, 3)).toBe(4)
  expect(L.moveSelection(0, "next", 0, 3)).toBe(-1)
})

test("restoreDispatches moves, focuses and raises, and refuses bad input", () => {
  const out = L.restoreDispatches("0xab", 3)
  expect(out).toHaveLength(3)
  expect(out[0]).toBe('hl.dsp.window.move({ workspace = "3", window = "address:0xab" })')
  expect(L.restoreDispatches("0xab", -98)).toEqual([])
  expect(L.restoreDispatches("nope", 1)).toEqual([])
})
