// Account sync for progress. Pure, so tests/search.test.mjs covers it.
// The first time a device links to an account, nothing is lost: visited places and done missions are unioned (earliest
// time wins), collectible counts take the higher number, and the save % takes whichever is set. After that each device
// keeps `base`, the copy it last synced, and merges one item at a time: what changed here since then goes up, what changed
// there comes down, so ticks made on two devices at once both survive. A linked device without a base (before 4.3) unions.
export function union(a = {}, b = {}) {
  const pick = (x = {}, y = {}) => { const o = { ...x }; for (const k in y) o[k] = o[k] ? Math.min(o[k], y[k]) : y[k]; return o }
  const found = { ...(a.found || {}) }
  for (const k in b.found || {}) found[k] = Math.max(found[k] || 0, b.found[k])
  // your pins: union by id; where both have the same pin, this side's edit wins
  const pins = [...(a.pins || []), ...(b.pins || []).filter(p => !(a.pins || []).some(q => q.id === p.id))]
  return { visited: pick(a.visited, b.visited), done: pick(a.done, b.done), found, savePct: a.savePct || b.savePct || "", fav: pick(a.fav, b.fav), pins }
}
// three-way merge. Where both sides changed the same thing: a tick beats no tick, the higher count wins, and for the
// save % and your own pins this device wins.
// the server may return a pin's fields in another order, so compare them sorted
const flat = v => JSON.stringify(v && typeof v === "object" ? Object.entries(v).sort() : v)
const same = (a, b) => flat(a) === flat(b)
export function merge(base = {}, a = {}, b = {}) {
  const each = (x = {}, m = {}, t = {}, both) => {
    const o = {}
    for (const k of new Set([...Object.keys(m), ...Object.keys(t)])) {
      const mine = !same(m[k], x[k]), theirs = !same(t[k], x[k])
      const v = mine && theirs ? both(m[k], t[k]) : theirs ? t[k] : m[k]
      if (v !== undefined) o[k] = v
    }
    return o
  }
  const tick = (m, t) => m && t ? Math.min(m, t) : m || t, most = (m, t) => Math.max(m || 0, t || 0)
  const byId = (ps = []) => Object.fromEntries(ps.map(p => [p.id, p]))
  return {
    visited: each(base.visited, a.visited, b.visited, tick), done: each(base.done, a.done, b.done, tick), fav: each(base.fav, a.fav, b.fav, tick),
    found: each(base.found, a.found, b.found, most),
    savePct: (a.savePct || "") !== (base.savePct || "") ? a.savePct || "" : b.savePct || "",
    pins: Object.values(each(byId(base.pins), byId(a.pins), byId(b.pins), (m, t) => m || t)),
  }
}
// local: { visited, done, found, savePct, dirty, linked, base }   remote: a flamingo_progress row or null
// returns { take: "local" | "remote" | "union" | "merge", progress, push }
export function reconcile(local, remote) {
  const mine = { visited: local.visited || {}, done: local.done || {}, found: local.found || {}, savePct: local.savePct || "", fav: local.fav || {}, pins: local.pins || [] }
  if (!remote) return { take: "local", progress: mine, push: true }
  const theirs = { visited: remote.visited || {}, done: remote.done || {}, found: remote.found || {}, savePct: remote.save_pct || "", fav: remote.fav || {}, pins: remote.pins || [] }
  if (!local.linked) return { take: "union", progress: union(mine, theirs), push: true }
  if (local.dirty) return local.base ? { take: "merge", progress: merge(local.base, mine, theirs), push: true } : { take: "union", progress: union(mine, theirs), push: true }
  return { take: "remote", progress: theirs, push: false }
}
export const toRow = (id, p) => ({ id, visited: p.visited, done: p.done, found: p.found, save_pct: p.savePct || null, fav: p.fav || {}, pins: p.pins || [] })
