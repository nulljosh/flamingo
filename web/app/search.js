// Search over places, regions, missions and collectibles. Pure functions so the tests (tests/search.test.mjs) and the
// Swift port (apple/Shared/Search.swift) can agree on the same ranking.

export const norm = s => (s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/['’`]/g, "").replace(/[^a-z0-9$]+/g, " ").trim()

// Score one text against the query: whole name first, then the start of a word, then anywhere. 0 is no match.
export function score(text, q) {
  const t = norm(text)
  if (!t || !q) return 0
  if (t === q) return 100
  if (t.startsWith(q)) return 80
  if ((" " + t).includes(" " + q)) return 60
  if (t.includes(q)) return 40
  // every query word starts a word in the text, in any order
  const words = q.split(" "), tw = t.split(" ")
  if (words.length > 1 && words.every(w => tw.some(x => x.startsWith(w)))) return 30
  return 0
}

// How many letters to change, add, drop or swap to turn one word into another.
function typos(a, b) {
  let prev2 = [], prev = Array.from({ length: b.length + 1 }, (_, i) => i)
  for (let i = 1; i <= a.length; i++) {
    const row = [i]
    for (let j = 1; j <= b.length; j++) {
      row[j] = Math.min(prev[j] + 1, row[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1))
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) row[j] = Math.min(row[j], prev2[j - 2] + 1)
    }
    prev2 = prev; prev = row
  }
  return prev[b.length]
}
// Only used when nothing matched: every query word is close to a word in the text. One slip from four letters, two from eight.
export function near(text, q) {
  const tw = norm(text).split(" ")
  return q.split(" ").every(w => {
    const ok = w.length >= 8 ? 2 : w.length >= 4 ? 1 : 0
    return tw.some(x => x.startsWith(w) || ok && x[0] === w[0] && x.length >= 4 && typos(w, x) <= ok)
  })
}

// Returns [{kind, item, score}] best first. Mission names only match when spoilers are on.
export function search(data, query, { spoilers = false, limit = 60 } = {}) {
  const q = norm(query)
  if (!q) return []
  const cats = Object.fromEntries(data.categories.map(c => [c.id, c]))
  const regs = Object.fromEntries(data.regions.map(r => [r.id, r]))
  const out = []
  for (const p of data.places) {
    let s = Math.max(score(p.name, q), score(p.en, q))
    if (!s) s = Math.max(score(cats[p.cat]?.one, q), score(cats[p.cat]?.name, q), score(cats[p.cat]?.en, q), score(p.kind, q)) * .5
    if (!s) s = score(regs[p.region]?.name, q) * .4
    if (!s) s = score(p.note, q) * .3
    if (s) out.push({ kind: "place", item: p, score: s + (p.x != null ? 1 : 0) + (p.cat === "district" ? 2 : 0) })
  }
  for (const r of data.regions) {
    const s = Math.max(score(r.name, q), score(r.short, q))
    if (s) out.push({ kind: "region", item: r, score: s + 5 })
  }
  for (const m of data.missions) {
    let s = spoilers && m.name ? score(m.name, q) : 0
    if (!s) s = score(`chapter ${m.chapter} mission ${m.n}`, q) * .6
    if (!s && spoilers) s = score(m.chapterTitle, q) * .3
    if (s) out.push({ kind: "mission", item: m, score: s })
  }
  for (const c of data.collectibles) {
    const s = Math.max(score(c.name, q), score(c.en, q))
    if (s) out.push({ kind: "collectible", item: c, score: s })
  }
  const secret = new Set()
  // a kind of shop or thing to do by its name or what else people call it, then single shops by name
  for (const l of data.layers || []) {
    if (l.spoiler && !spoilers) { secret.add(l.id); continue }
    const s = Math.max(score(l.name, q), score(l.one, q), (" " + norm(l.also)).includes(" " + q) ? 55 : 0)
    if (s) out.push({ kind: "layer", item: l, score: s + 5 })
  }
  for (const p of data.spots || []) {
    if (secret.has(p.set)) continue
    const s = Math.max(score(p.name, q), score(p.en, q)) * .9
    if (s) out.push({ kind: "spot", item: p, score: s })
  }
  if (!out.length) {
    const add = (kind, list, name) => list.forEach(item => near(name(item), q) && out.push({ kind, item, score: 10 }))
    add("region", data.regions, r => r.name); add("place", data.places, p => p.name); add("collectible", data.collectibles, c => c.name); add("layer", (data.layers || []).filter(l => !secret.has(l.id)), l => l.name)
    if (spoilers) add("mission", data.missions, m => m.name)
  }
  const seen = {}   // the limit is per kind, so many places can't push the missions out
  return out.sort((a, b) => b.score - a.score || (a.item.name || "").localeCompare(b.item.name || "")).filter(r => (seen[r.kind] = (seen[r.kind] || 0) + 1) <= limit)
}
