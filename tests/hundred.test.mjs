// The 100% checklist: the lines add up, the percentage never lies at the ends, and a plan fits its time.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { total, share, shown, quickest, plan } from "../web/app/hundred.js"
const d = JSON.parse(readFileSync(new URL("../web/data/leonida.json", import.meta.url))), rows = d.hundred.flatMap(g => g.rows)

test("35 lines worth 100% together", () => {
  assert.deepEqual(d.hundred.map(g => g.rows.length), [12, 20, 3])
  assert.equal(rows.reduce((s, r) => s + r.pct, 0), 100)
  assert.equal(new Set(rows.map(r => r.id)).size, 35)
  assert.ok(rows.every(r => r.need > 0 && (!r.of || r.of >= r.need)))
})
test("what a line fills in from, and opens, is on the map", () => {
  const sum = ids => ids.reduce((s, id) => s + d.collectibles.find(c => c.id === id).total, 0)
  for (const r of rows) {
    if (r.fill === "missions") assert.equal(d.missions.length, r.of)
    else if (r.fill?.startsWith("cat:")) assert.equal(d.places.filter(p => p.cat === r.fill.slice(4)).length, r.of, r.id)
    else if (r.fill) assert.equal(sum(r.fill.slice(6).split(",")), r.of, r.id)
    if (r.see) assert.ok(d.layers.some(l => `layer/${l.id}` === r.see), r.see)
  }
})
test("the percentage", () => {
  const all = r => r.need, none = () => 0
  assert.equal(shown(total(d.hundred, none)), "0"); assert.equal(shown(total(d.hundred, all)), "100"); assert.equal(shown(total(d.hundred, r => r.of * 9 + 999)), "100")
  assert.equal(shown(total(d.hundred, r => r.id === "animals" ? 99 : r.need)), "99.9")
  assert.equal(shown(total(d.hundred, r => r.id === "story" ? 91 : 0)), "50")
  assert.equal(share({ pct: 2, need: 22 }, 11), 1); assert.equal(share({ pct: 2, need: 22 }, -4), 0)
})
test("the quickest lines are the ones nearly done", () => {
  const q = quickest(d.hundred, r => r.id === "flamingos" ? 99 : 0).map(x => x.r.id)
  assert.equal(q[0], "flamingos"); assert.equal(q.length, 3); assert.ok(!q.includes("story") && !q.includes("narcotics"))
  assert.deepEqual(quickest(d.hundred, r => r.need), [])
})
test("a plan takes the closest first, fits the time and stops at what's needed", () => {
  const at = { x: 0, y: 0 }, items = [5, 1, 3, 2].map(x => ({ id: `a${x}`, x, y: 0 }))
  assert.deepEqual(plan([{ left: 9, items }], at, 30, 1000).stops.map(p => p.id), ["a1", "a2", "a3", "a5"])
  assert.deepEqual(plan([{ left: 2, items }], at, 30, 1000), { stops: [items[1], items[3]], minutes: 6 })
  assert.deepEqual(plan([{ left: 9, items }], at, 7, 1000).stops.length, 2)
  assert.deepEqual(plan([], at, 60, 15), { stops: [], minutes: 0 })
  assert.equal(items.length, 4)
})
