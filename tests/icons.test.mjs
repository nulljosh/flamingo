// Icons: everything on the map has its own drawing, the pages and the apps carry the same ones, and each can be read.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { icons, symbol, svg } from "../scripts/icons.mjs"
const read = f => readFileSync(new URL(`../${f}`, import.meta.url), "utf8")
const d = JSON.parse(read("web/data/leonida.json")), page = read("web/app/index.html"), home = read("web/index.html")

test("every category, kind and collectible has a drawing", () => {
  for (const x of [...d.categories, ...d.layers, ...d.collectibles, { id: "service" }, { id: "todo" }]) assert.ok(icons[x.id], x.id)
})

test("the pages and the apps are up to date: node scripts/icons.mjs", () => {
  for (const id of Object.keys(icons)) {
    assert.ok(page.includes(symbol(id)), `app page: ${id}`)
    assert.equal(read(`apple/Flamingo/Icons.xcassets/i-${id}.imageset/i-${id}.svg`), svg(id), `apps: ${id}`)
    if (home.includes(`<symbol id="i-${id}"`)) assert.ok(home.includes(symbol(id)), `landing page: ${id}`)
  }
  for (const [, id] of (page + read("web/app/app.js")).matchAll(/(?:href="#i-|icon\("|disc\(")([a-z-]+)"/g)) assert.ok(page.includes(`id="i-${id}"`), `no drawing for ${id}`)
})

test("white or near-black always reads on a category's colour (4.5:1)", () => {
  const lum = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255).map(v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((a, v, i) => a + v * [.2126, .7152, .0722][i], 0)
  const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + .05) / (y + .05) }
  for (const x of [...d.categories, ...d.layers, ...d.regions, { id: "collectible", color: "#ff9500" }, { id: "service", color: "#0a84ff" }, { id: "button", color: "#d91f6c" }]) {
    const ink = lum(x.color) > .199 ? "#16181d" : "#ffffff"   // the same rule as Color.inkOn in the apps
    assert.ok(ratio(x.color, ink) >= 4.5, `${x.id} ${x.color}: ${ratio(x.color, ink).toFixed(2)}`)
  }
})

test("every colour the app's stylesheet uses is set in it", () => {
  const css = read("web/app/app.css"), all = css + page + read("web/app/app.js")
  for (const [, v] of css.matchAll(/var\((--[a-z0-9-]+)\)/g)) assert.ok(new RegExp(`${v}["']?\\s*[:,]`).test(all), v)
})
