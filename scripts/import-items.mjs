// Where every collectible is, from GTAVIMap (https://jeanropke.github.io/GTAVIMap/), into scripts/geo/leonida-items.json:
//   node scripts/import-items.mjs && node scripts/build-data.mjs
// Its terms: "You may reuse the data collected by GTAVIMap, subject to the rights of the game's owners." Joshua chose to use it
// on 2026-12-15, with credit. We take positions and names only, no pictures or text. A set ships only when its count matches
// the game's own total, so watches (39 of 34), cards and meditation spots (11 of 18) wait.
// An id is the set's prefix plus the source's key. Players' ticks are stored by it, so tests/ids.json keeps every one.
import { readFileSync, writeFileSync } from "node:fs"
const BASE = "https://jeanropke.github.io/GTAVIMap/"
const get = async f => { const r = await fetch(BASE + f); if (!r.ok) throw new Error(`${f}: ${r.status}`); return r.json() }
const { ax, bx, ay, by } = JSON.parse(readFileSync(new URL("geo/leonida-geo.json", import.meta.url))).transform
const files = {}, names = await get("locales/en.json")
const group = async (file, key) => (files[file] ||= await get(`data/gtavi/native-${file}.json`)).find(s => s.key === key)?.markers || []

// our set id, id prefix, one of them, the game's total, then [file, group] pairs
const SETS = [
  ["cocaine-flamingos", "fl", "Flamingo", 125, ["cocaine-flamingos", "native_cocaine_flamingos"]],
  ["ramp-jumps", "jump", "Stunt jump", 130, ["stunt-jumps", "native_stunt_jumps"]],
  ["bridge-flights", "bridge", "Bridge", 202, ["aerial-stunts", "native_under_bridges"]],
  ["knife-flights", "knife", "Knife flight", 40, ["aerial-stunts", "native_knife_flights"]],
  ["base-jumps", "base", "Base jump", 25, ["base-jumps", "native_base_jumps"]],
  ["basketball-hoops", "hoop", "Hoop", 100, ["catalog-locations", "native_world_basketball_hoops"], ["world-activities", "native_world_basketball_hoops"]],
  ["shipwrecks", "wreck", "Wreck", 33, ["scanning-collections", "native_underwater_discoveries"]],
  ["waink-scans", "waink", "WAiNK scan", 108, ...["landmarks", "curiosities", "sculptures", "peewees_billboards", "no_flusher_tags"].map(k => ["scanning-collections", `native_waink_${k}`])],
]
const short = k => k.replace(/^native_(under_bridges|knife_flights|stuntjump|basejump|catalog|world_entity)_/, "").replace(/^(flamingo|underwater|waink)_/, "").replaceAll("_", "-")
const sets = []
for (const [id, pre, one, total, ...from] of SETS) {
  const all = (await Promise.all(from.map(([f, k]) => group(f, k)))).flat(), seen = new Set(), items = []
  for (const m of all) {
    const spot = `${m.x.toFixed(1)},${m.y.toFixed(1)}`
    if (seen.has(spot)) continue   // the same thing listed twice
    seen.add(spot)
    const name = (names[`base.${m.key}.name`] || "").replace(" - ", ", ")
    items.push({ id: `${pre}:${short(m.key)}`, x: +(m.x * ax + bx).toFixed(1), y: +(m.y * ay + by).toFixed(1), ...(name ? { name } : {}) })
  }
  if (items.length !== total) throw new Error(`${id}: ${items.length} of ${total}`)
  sets.push({ id, pre, one, items })
}
writeFileSync(new URL("geo/leonida-items.json", import.meta.url), `{"source":"GTAVIMap, ${BASE}","fetched":"${new Date().toISOString().slice(0, 10)}","sets":[\n` +
  sets.map(s => `{"id":"${s.id}","pre":"${s.pre}","one":"${s.one}","items":[\n${s.items.map(i => JSON.stringify(i)).join(",\n")}\n]}`).join(",\n") + "\n]}\n")
console.log(sets.map(s => `${s.id} ${s.items.length}`).join(", "))
