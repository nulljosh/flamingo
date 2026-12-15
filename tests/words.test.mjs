// Spanish is complete: every phrase the site asks for, and every word of the map data, has a translation that keeps its blanks.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import { pickLang, translate, short } from "../web/app/words.js"
import { search } from "../web/app/search.js"

const read = p => readFileSync(new URL(p, import.meta.url), "utf8"), json = p => JSON.parse(read(p))
const es = json("../web/data/es.json"), app = read("../web/app/app.js"), page = read("../web/app/index.html")
const blanks = s => [...s.matchAll(/\{\w+\}/g)].map(m => m[0]).sort().join()

test("every phrase in the app has Spanish", () => {
  const asked = new Set()
  // each tr(...) and count(...) call, strings inside it included, whatever picks between them
  for (const m of app.matchAll(/\b(?:tr|count)\(/g)) {
    let i = m.index + m[0].length, depth = 1, str = null, text = ""
    for (; i < app.length && depth; i++) {
      const c = app[i]
      if (str) { if (c === "\\") { text += app[++i]; continue } if (c === str) { if (str === '"' && !/^[a-z-]*$/.test(text)) asked.add(text); str = null   // lower-case words are ids
       ; text = "" } else text += c }
      else if (c === '"' || c === "`") str = c
      else if ("([{".includes(c)) depth++
      else if (")]}".includes(c)) depth--
    }
  }
  for (const m of page.matchAll(/aria-label="([^"]+)"/g)) asked.add(m[1])
  assert.ok(asked.size > 150, `only found ${asked.size}`)
  assert.deepEqual([...asked].filter(s => !es.ui[s] && s.trim().length > 2), [])
})

test("every phrase in the apps has Spanish, and none is left out of tr()", () => {
  const dirs = ["../apple/Flamingo/", "../apple/Mac/"], missing = [], bare = []
  for (const dir of dirs) for (const f of readdirSync(new URL(dir, import.meta.url)).filter(f => f.endsWith(".swift") && f !== "Drive.swift")) {
    const code = read(dir + f).split("\n").filter(l => !/^\s*\/\//.test(l)).join("\n")
    for (const m of code.matchAll(/\btr\("((?:[^"\\]|\\.)*)"/g)) if (!es.ui[JSON.parse(`"${m[1]}"`)]) missing.push(`${f}: ${m[1]}`)
    for (const m of code.matchAll(/\b(?:Text|Label|Button|Toggle|Section|Link|TextField|SecureField|LabeledContent|Note|navigationTitle|accessibilityLabel|help|row|head|wide)\("([A-Z][a-z][^"\\]*)"/g)) if (m[1] !== "Flamingo") bare.push(`${f}: ${m[1]}`)
  }
  assert.deepEqual(missing, []); assert.deepEqual(bare, [])
})

test("every word of the map data has Spanish", () => {
  const d = json("../web/data/leonida.json"), need = [d.disclaimer, ...Object.values(d.tips).flat()]
  const tick = t => t ? [t.todo, t.done] : []
  for (const c of d.categories) need.push(c.name, c.one, ...tick(c.tick))
  for (const g of d.layerGroups) need.push(g.name)
  for (const l of d.layers) need.push(l.name, l.one, l.note, ...tick(l.tick))
  for (const r of d.regions) need.push(r.inspiration, r.blurb)
  for (const c of d.collectibles) need.push(c.name, c.note, c.one)
  assert.deepEqual([...new Set(need)].filter(s => s && !es.data[s]), [])
  assert.deepEqual(d.places.filter(p => p.note && !es.notes[p.id]).map(p => p.id), [])
  const ids = new Set(d.places.map(p => p.id))
  assert.deepEqual([...Object.keys(es.notes), ...Object.keys(es.names)].filter(id => !ids.has(id)), [])
  assert.deepEqual(d.layers.filter(l => !es.also[l.id]).map(l => l.id), [])
})

test("a translation keeps the blanks the app fills in", () => {
  for (const [en, s] of Object.entries(es.ui)) assert.equal(blanks(s), blanks(en), en)
  for (const s of [...Object.values(es.ui), ...Object.values(es.data), ...Object.values(es.notes), ...Object.values(es.spots)]) assert.ok(s.trim() && !s.includes("—"), s)
})

test("the language follows the setting, then the browser", () => {
  assert.equal(pickLang("", ["es-MX", "en"]), "es"); assert.equal(pickLang("", ["fr-CA", "en-US"]), "en"); assert.equal(pickLang("", ["de"]), "en")
  assert.equal(pickLang("en", ["es"]), "en"); assert.equal(pickLang("es", ["en"]), "es"); assert.equal(pickLang(undefined, []), "en")
  assert.equal(short("Refugios y garajes"), "Refugios"); assert.equal(short("Ports, roads & airports"), "Ports")
})

test("in Spanish, search finds a place by either name", () => {
  const d = translate(json("../web/data/leonida.json"), es)
  const first = q => search(d, q, { spoilers: true })[0]
  assert.equal(d.places.find(p => p.id === "lake-leonida").name, "Lago Leonida")
  for (const q of ["lago leonida", "lake leonida"]) assert.equal(first(q)?.item.id, "lake-leonida", q)
})
