// Where every shop, service and thing to do is, into scripts/geo/leonida-spots.json:
//   node scripts/import-spots.mjs && node scripts/build-data.mjs
// Positions and names come from GTAVIMap, on the same terms as the collectibles (see import-items.mjs). ATMs and chargers have
// no name there, so they take the neighbourhood of the nearest GTADB landmark (CC BY 4.0). No pictures, no text.
// An id is the layer's id plus the source's key, kept in tests/ids.json like every other id.
import { readFileSync, writeFileSync } from "node:fs"
import { LAYERS } from "./layers.mjs"
import { DATA } from "./es.mjs"
const BASE = "https://jeanropke.github.io/GTAVIMap/", MARKS = "https://raw.githubusercontent.com/rolux/gtadb.org/main/map/data/6/landmarks.json"
const get = async u => { const r = await fetch(u); if (!r.ok) throw new Error(`${u}: ${r.status}`); return r.json() }
const { ax, bx, ay, by } = JSON.parse(readFileSync(new URL("geo/leonida-geo.json", import.meta.url))).transform
const FILES = ["gas-stations", "vehicle-services", "transport-garages", "shop-regions", "charger-regions", "catalog-locations", "world-activities", "establishments", "story-venues", "style-regions", "thrift-regions", "cafes-convenience", "food-regions", "shop-name-fallbacks",
  "races", "criminal-compounds", "operation-regions", "fishing-hotspots", "golf-courses", "minigolf-venues", "random-encounters", "safes-vehicles", "kenton-relics", "doubloons", "story-standout-vehicles", "vehicle-locations",
  "style-magazines", "magazine-collections", "scanning-collections", "1010-murals", "book-swaps", "easter-eggs"]
const names = await get(BASE + "locales/en.json"), spanish = await get(BASE + "locales/es-419.json"), groups = {}
for (const f of FILES) for (const g of await get(`${BASE}data/gtavi/native-${f}.json`)) if (g.markers) (groups[g.key] ||= []).push(...g.markers)

// One animal each, seen in several places: the pin goes on the sighting nearest the middle of them all.
groups["@legendary"] = []
for (const k of ["alligator_golf_course", "alligator", "bear_black", "boar", "coyote", "crocodile", "deer", "fox", "panther"]) {
  const { positions: ps } = await get(`${BASE}data/gtavi/wildlife/${k}_legendary.json`), mid = [0, 1].map(i => ps.reduce((a, p) => a + p[i], 0) / ps.length)
  const [x, y] = ps.reduce((a, p) => Math.hypot(p[0] - mid[0], p[1] - mid[1]) < Math.hypot(a[0] - mid[0], a[1] - mid[1]) ? p : a)
  const name = Object.entries(names).find(([id]) => id === `ui.wildlife.${k}_legendary` || id === `base.${k}_legendary.name`)?.[1]
  if (!name) throw new Error(`${k}: no name`)
  groups["@legendary"].push({ key: k, name: name.replace(/^Unique /, "Rare "), x, y })
}
// the encounters are one group for each kind, and each of its spots goes by the kind's name
groups["random_encounter_*"] = Object.keys(groups).filter(k => k.startsWith("random_encounter_")).flatMap(k => groups[k].map(m => ({ ...m, name: names[`base.${k}.name`] })))

// these race meets are named after where they start, so the series goes in front
for (const [k, n] of [["animal_crackers", "Animal Crackers"], ["hit_n_run_vc", "Hit 'n' Run VC"]]) groups[k] = groups[k].map(m => ({ ...m, name: `${n}, ${names[`base.${m.key}.name`]}` }))

// "Xero Gas, Tequesta, Vice City" is a landmark in Tequesta: its name without the first part is the neighbourhood
const marks = Object.values(await get(MARKS)).map(m => ({ x: m[1]?.[0], y: m[1]?.[1], hood: String(m[0]).split(", ").slice(1)[0] })).filter(m => m.x != null && m.hood && !/county|leonida|\d/i.test(m.hood))
const hood = p => { let best = null, d = 900; for (const m of marks) { const e = Math.hypot(m.x - p.x, m.y - p.y); if (e < d) { d = e; best = m.hood } } return best }
const short = k => k.replace(/^native_(world_entity|catalog|script_rpf|shop_region|service|activity_location|gas_station|story_venue|big_bank)_/, "").replaceAll("_", "-")

// The game's own Spanish for every name here that has one, part by part: "Attempted Carjacking, Little Cuba" keeps its neighbourhood
const es = {}
for (const [k, v] of Object.entries(names)) if (k.endsWith(".name") && spanish[k] && spanish[k] !== v && !/^[A-ZÁÉÍÓÚÑ ]+$/.test(spanish[k])) es[v] ??= spanish[k].replace(/[\])]$/, m => v.endsWith(")") || spanish[k].includes("(") ? ")" : m)
const inSpanish = name => {
  const whole = es[name] || es[name.replace(", ", " - ")]?.replace(" - ", ", ") || es[name.replace(/^Trash art, /, "Geographies of Trash - ")]?.replace("Geographies of Trash - ", "Arte con basura, ")
  if (whole) return whole
  const [first, ...rest] = name.split(", "), f = DATA[first] || es[first] || (first === "Trash art" ? "Arte con basura" : first.startsWith("Rare ") && es[first.replace("Rare ", "Unique ")])
  return f ? [f, ...rest].join(", ") : name
}
const NUMBERED = new Set(["safe", "coin", "swap"])   // the source has no name for most of these, so the neighbourhood names them all
const layers = LAYERS.map(l => {
  const items = []
  for (const m of l.from.flatMap(k => { if (!groups[k]) throw new Error(`no group ${k}`); return groups[k] })) {
    if (m.hidden) continue   // the source keeps these back as unsure or a spoiler
    let name = (m.name || names[`base.${m.key}.name`] || "").replace("Top Fun Drones - ", "").replace("Geographies of Trash - ", "Trash art, ").replace(" - ", ", ").trim()
    if (NUMBERED.has(l.id) || name === l.one) name = ""
    // the same shop listed twice, or two counters of one shop: within 20 m with the same name
    if (items.some(i => i.name === name && Math.hypot(i.gx - m.x, i.gy - m.y) < 20)) continue
    items.push({ id: `${l.id}:${short(m.key)}`, name, gx: m.x, gy: m.y })
  }
  // the same encounter can start in 40 places, so the neighbourhood tells them apart
  if (l.id === "encounter") for (const i of items) { const h = hood({ x: i.gx, y: i.gy }); if (h) i.name += `, ${h}` }
  for (const i of items) if (!i.name) { const h = hood({ x: i.gx, y: i.gy }); i.name = h ? `${l.one}, ${h}` : l.one }
  return { id: l.id, items: items.map(({ id, name, gx, gy }) => ({ id, x: +(gx * ax + bx).toFixed(1), y: +(gy * ay + by).toFixed(1), name })) }
})
const distinct = [...new Set(layers.flatMap(l => l.items.map(i => i.name)))].map(n => [n, inSpanish(n)]).filter(([a, b]) => a !== b)
writeFileSync(new URL("geo/leonida-es.json", import.meta.url), `{\n${distinct.map(([a, b]) => `${JSON.stringify(a)}: ${JSON.stringify(b)}`).join(",\n")}\n}\n`)
console.log(`${distinct.length} names in Spanish`)
writeFileSync(new URL("geo/leonida-spots.json", import.meta.url), `{"source":"GTAVIMap, ${BASE}; neighbourhood names from GTADB (CC BY 4.0)","fetched":"${new Date().toISOString().slice(0, 10)}","layers":[\n` +
  layers.map(l => `{"id":"${l.id}","items":[\n${l.items.map(i => JSON.stringify(i)).join(",\n")}\n]}`).join(",\n") + "\n]}\n")
console.log(layers.map(l => `${l.id} ${l.items.length}`).join(", "), "=", layers.reduce((n, l) => n + l.items.length, 0))
