// Checks on web/data/leonida.json: ids are unique, every pin sits on land and inside its own region.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const d = JSON.parse(readFileSync(new URL("../web/data/leonida.json", import.meta.url)))
const items = JSON.parse(readFileSync(new URL("../web/data/items.json", import.meta.url)))
const spots = JSON.parse(readFileSync(new URL("../web/data/spots.json", import.meta.url)))
const inside = ([x, y], poly) => {
  let c = false
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [x1, y1] = poly[i], [x2, y2] = poly[j]
    if ((y1 > y) !== (y2 > y) && x < (x2 - x1) * (y - y1) / (y2 - y1) + x1) c = !c
  }
  return c
}
const near = ([x, y], poly, r) => poly.some(([px, py]) => Math.hypot(px - x, py - y) < r)
const shapes = [d.map.land, ...d.map.islands.map(i => i.pts)]
const pins = d.places.filter(p => p.x != null && p.cat !== "people")

test("ids are unique", () => {
  for (const list of [d.places, d.missions, d.collectibles, d.regions]) {
    const ids = list.map(x => x.id)
    assert.equal(new Set(ids).size, ids.length)
  }
})

test("every pin is on land or the shore (bays and reefs are nature pins and may sit in the water)", () => {
  const off = pins.filter(p => p.cat !== "nature" && !shapes.some(s => inside([p.x, p.y], s) || near([p.x, p.y], s, 8)))
  assert.deepEqual(off.map(p => p.id), [])
})

test("every pin is inside its region", () => {
  const region = Object.fromEntries(d.regions.map(r => [r.id, r]))
  const wrong = pins.filter(p => p.region && !inside([p.x, p.y], region[p.region].poly) && !near([p.x, p.y], region[p.region].poly, 12))
  assert.deepEqual(wrong.map(p => `${p.id} (${p.region})`), [])
})

// A player's ticks are stored by id, so an id that has shipped can never go away or change.
// retired on purpose: stunt-jumps counted all four kinds of stunt; ramp-jumps replaced it and shows the old count
const RETIRED = new Set(["stunt-jumps"])
test("every id that ever shipped still exists", () => {
  const now = new Set([...[...d.places, ...d.missions, ...d.collectibles].map(x => x.id), ...[...items.sets, ...spots.sets].flatMap(s => s.items.map(i => i[0]))])
  const gone = JSON.parse(readFileSync(new URL("ids.json", import.meta.url))).filter(id => !now.has(id) && !RETIRED.has(id))
  assert.deepEqual(gone, [])
})

test("the page, the code, the offline cache and the data agree on one version", () => {
  const read = f => readFileSync(new URL(`../web/${f}`, import.meta.url), "utf8")
  const vs = [...(read("app/index.html") + read("app/app.js") + read("sw.js")).matchAll(/(?:app\.css|app\.js|leonida\.json|streets\.json|items\.json|spots\.json)\?v=(\d+)/g)].map(m => m[1])
  assert.equal(vs.length, 10); assert.equal(new Set(vs).size, 1)
  assert.match(read("sw.js"), new RegExp(`flamingo-v${vs[0]}"`))
})

test("robberies: 35 shops, none without a region, and no mission names in the tips", () => {
  const shops = d.places.filter(p => p.cat === "robbery")
  assert.equal(shops.length, 35); assert.ok(shops.every(p => p.region && ["pawn", "jeweler"].includes(p.kind)))
  const names = d.missions.map(m => m.name).filter(Boolean)
  assert.deepEqual(d.tips.robbery.filter(t => names.some(n => t.includes(n))), [])
})

test("streets: whole numbers, inside the map, and the highways reach every mainland region", () => {
  const s = JSON.parse(readFileSync(new URL("../web/data/streets.json", import.meta.url)))
  const lines = l => { let x = 0, y = 0; const out = []; for (let i = 0; i < l.length; i += 2) out.push([(x += l[i]) / 10, (y += l[i + 1]) / 10]); return out }
  assert.match(s.source, /gtadb/i)
  assert.ok(s.streets.length > 3000 && s.highways.length > 300)
  const all = [...s.streets, ...s.highways]
  assert.ok(all.every(l => l.length >= 4 && l.length % 2 === 0 && l.every(Number.isInteger)))
  const xs = shapes.flat().map(p => p[0]), ys = shapes.flat().map(p => p[1]), box = [Math.min(...xs) - 20, Math.min(...ys) - 20, Math.max(...xs) + 20, Math.max(...ys) + 20]
  assert.equal(all.flatMap(lines).filter(([x, y]) => x < box[0] || y < box[1] || x > box[2] || y > box[3]).length, 0)
  const pts = s.highways.flatMap(lines)
  assert.deepEqual(d.regions.filter(r => !pts.some(p => inside(p, r.poly))).map(r => r.id), [])
})

test("collectible pins: every set is complete, ids are its own, and they sit where they should", () => {
  const all = items.sets.flatMap(s => s.items), ids = all.map(i => i[0]), at = id => items.sets.find(s => s.id === id).items
  const dry = i => shapes.some(s => inside([i[1], i[2]], s))
  assert.equal(new Set(ids).size, ids.length); assert.equal(ids.length, 763)
  for (const s of items.sets) {
    const c = d.collectibles.find(c => c.id === s.id)
    assert.equal(s.items.length, c.total, s.id); assert.equal(s.pre, c.pre); assert.equal(s.one, c.one)
    assert.ok(s.items.every(i => i[0].startsWith(s.pre + ":") && i[4] && d.regions.some(r => r.id === i[3])), s.id)
    assert.equal(new Set(s.items.map(i => i[4])).size, s.items.length, `${s.id}: two share a name`)
  }
  assert.ok(all.every(i => i[1] > -20 && i[1] < 1020 && i[2] > -20 && i[2] < 1240))
  assert.equal(at("shipwrecks").filter(dry).length, 0); assert.ok(at("basketball-hoops").every(dry)); assert.ok(at("base-jumps").every(dry))
})

test("the map credits its sources", () => { assert.match(d.credits, /gtadb/i); assert.match(d.credits, /GTAVIMap/); assert.match(items.source, /GTAVIMap/) })

test("shops and things to do: every layer is complete, ids are its own or a place's, and they're on dry land", () => {
  const places = new Map(d.places.map(p => [p.id, p])), seen = new Set()
  assert.deepEqual(spots.sets.map(s => s.id), d.layers.map(l => l.id))
  for (const l of d.layers) {
    const rows = spots.sets.find(s => s.id === l.id).items
    assert.equal(rows.length, l.total, l.id); assert.ok(d.layerGroups.some(g => g.id === l.group), l.id); assert.ok(l.note && l.symbol && l.one, l.id)
    for (const [id, x, y, region, name] of rows) {
      const p = places.get(id)
      if (p) assert.deepEqual([x, y, name], [p.x, p.y, p.name]); else { assert.ok(id.startsWith(l.id + ":"), id); assert.ok(!seen.has(id), id); seen.add(id) }
      assert.ok(name && d.regions.some(r => r.id === region), id)
    }
    if (["fish", "relic", "coin"].includes(l.id)) continue   // these belong in the water
    const wet = rows.filter(([, x, y]) => !shapes.some(s => inside([x, y], s) || near([x, y], s, 8)))
    assert.ok(wet.length <= rows.length * .03, `${l.id}: ${wet.length} in the water`)
  }
  const pre = items.sets.map(s => s.pre)
  assert.deepEqual(d.layers.filter(l => pre.includes(l.id)).map(l => l.id), [])
})
