// Where every shop and service is, into scripts/geo/leonida-spots.json:
//   node scripts/import-spots.mjs && node scripts/build-data.mjs
// Positions and names come from GTAVIMap, on the same terms as the collectibles (see import-items.mjs). ATMs and chargers have
// no name there, so they take the neighbourhood of the nearest GTADB landmark (CC BY 4.0). No pictures, no text.
// An id is the layer's id plus the source's key, kept in tests/ids.json like every other id.
import { readFileSync, writeFileSync } from "node:fs"
import { LAYERS } from "./layers.mjs"
const BASE = "https://jeanropke.github.io/GTAVIMap/", MARKS = "https://raw.githubusercontent.com/rolux/gtadb.org/main/map/data/6/landmarks.json"
const get = async u => { const r = await fetch(u); if (!r.ok) throw new Error(`${u}: ${r.status}`); return r.json() }
const { ax, bx, ay, by } = JSON.parse(readFileSync(new URL("geo/leonida-geo.json", import.meta.url))).transform
const FILES = ["gas-stations", "vehicle-services", "transport-garages", "shop-regions", "charger-regions", "catalog-locations", "world-activities", "establishments", "story-venues", "style-regions", "thrift-regions", "cafes-convenience", "food-regions", "shop-name-fallbacks"]
const names = await get(BASE + "locales/en.json"), groups = {}
for (const f of FILES) for (const g of await get(`${BASE}data/gtavi/native-${f}.json`)) if (g.markers) (groups[g.key] ||= []).push(...g.markers)

// "Xero Gas, Tequesta, Vice City" is a landmark in Tequesta: its name without the first part is the neighbourhood
const marks = Object.values(await get(MARKS)).map(m => ({ x: m[1]?.[0], y: m[1]?.[1], hood: String(m[0]).split(", ").slice(1)[0] })).filter(m => m.x != null && m.hood && !/county|leonida|\d/i.test(m.hood))
const hood = p => { let best = null, d = 900; for (const m of marks) { const e = Math.hypot(m.x - p.x, m.y - p.y); if (e < d) { d = e; best = m.hood } } return best }
const short = k => k.replace(/^native_(world_entity|catalog|script_rpf|shop_region|service|activity_location|gas_station|story_venue|big_bank)_/, "").replaceAll("_", "-")

const layers = LAYERS.map(l => {
  const items = []
  for (const m of l.from.flatMap(k => { if (!groups[k]) throw new Error(`no group ${k}`); return groups[k] })) {
    if (m.hidden) continue   // the source keeps these back as unsure or a spoiler
    const name = (names[`base.${m.key}.name`] || "").replace(" - ", ", ").trim()
    // the same shop listed twice, or two counters of one shop: within 20 m with the same name
    if (items.some(i => i.name === name && Math.hypot(i.gx - m.x, i.gy - m.y) < 20)) continue
    items.push({ id: `${l.id}:${short(m.key)}`, name, gx: m.x, gy: m.y })
  }
  for (const i of items) if (!i.name) { const h = hood({ x: i.gx, y: i.gy }); i.name = h ? `${l.one}, ${h}` : l.one }
  return { id: l.id, items: items.map(({ id, name, gx, gy }) => ({ id, x: +(gx * ax + bx).toFixed(1), y: +(gy * ay + by).toFixed(1), name })) }
})
writeFileSync(new URL("geo/leonida-spots.json", import.meta.url), `{"source":"GTAVIMap, ${BASE}; neighbourhood names from GTADB (CC BY 4.0)","fetched":"${new Date().toISOString().slice(0, 10)}","layers":[\n` +
  layers.map(l => `{"id":"${l.id}","items":[\n${l.items.map(i => JSON.stringify(i)).join(",\n")}\n]}`).join(",\n") + "\n]}\n")
console.log(layers.map(l => `${l.id} ${l.items.length}`).join(", "), "=", layers.reduce((n, l) => n + l.items.length, 0))
