// The app in English or Spanish. English text is the key: tr("Back") gives "Atrás" when Spanish is on, and "Back" when it
// isn't or when a phrase has no Spanish. The words come from scripts/es.mjs, by way of data/es.json.
const saved = (() => { try { return JSON.parse(localStorage.getItem("flamingo.v1") || "{}").lang } catch {} })()
export const LANGS = [["", "System"], ["en", "English"], ["es", "Español"]]
export const pickLang = (choice, wanted) => ["en", "es"].includes(choice) ? choice : (wanted.map(l => l.slice(0, 2).toLowerCase()).find(l => l === "en" || l === "es") || "en")
export const lang = pickLang(saved, typeof navigator === "undefined" ? [] : navigator.languages || [navigator.language || "en"])
const words = lang === "es" && typeof document !== "undefined" ? await fetch("../data/es.json?v=25").then(r => r.ok ? r.json() : null).catch(() => null) : null

export const tr = (s, v = {}) => (words?.ui[s] ?? s).replace(/\{(\w+)\}/g, (_, k) => v[k] ?? "")
export const count = (n, one, many) => tr(n === 1 ? one : many, { n: num(n) })
// "won" after a count: Spanish needs the plural, "0 de 29 ganadas"
export const many = done => done.toLowerCase() + (words ? "s" : "")
export const num = n => n.toLocaleString(lang)
export const short = name => name.split(/ & | y |,/)[0]   // "Safehouses & garages" on a small button

// Puts the map data into Spanish where it has any. Names keep their English in `en`, so a search finds either.
export function translate(data, w = words) {
  if (!w) return data
  const d = s => w.data[s] ?? s, tick = t => t && { todo: d(t.todo), done: d(t.done) }
  for (const c of data.categories) Object.assign(c, { en: `${c.name} ${c.one}`, name: d(c.name), one: d(c.one), ...(c.tick ? { tick: tick(c.tick) } : {}) })
  for (const g of data.layerGroups) g.name = d(g.name)
  for (const g of data.hundred) { g.name = d(g.name); for (const r of g.rows) r.name = d(r.name) }
  for (const l of data.layers) Object.assign(l, { also: `${l.name} ${l.one} ${l.also} ${w.also[l.id] || ""}`, name: d(l.name), one: d(l.one), note: d(l.note), ...(l.tick ? { tick: tick(l.tick) } : {}) })
  for (const r of data.regions) Object.assign(r, { inspiration: d(r.inspiration), blurb: d(r.blurb) })
  for (const c of data.collectibles) Object.assign(c, { en: c.name, name: d(c.name), note: d(c.note), ...(c.one ? { one: d(c.one) } : {}) })
  for (const p of data.places) Object.assign(p, { en: p.name, name: w.names[p.id] ?? p.name, note: w.notes[p.id] ?? d(p.note) })
  for (const k in data.tips) data.tips[k] = data.tips[k].map(d)
  data.disclaimer = d(data.disclaimer)
  return data
}
export const spotName = name => words?.spots[name] ?? name
