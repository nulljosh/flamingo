// How far along a 100% save is, the quickest lines to finish, and a plan for the time you've got.
// Pure, so tests/hundred.test.mjs and the Swift port (apple/Flamingo/Hundred.swift) agree.

// have: row -> how many are done. A line fills up evenly and never past its share.
export const share = (r, n) => r.pct * Math.min(1, Math.max(0, n) / r.need)
export const total = (groups, have) => groups.flatMap(g => g.rows).reduce((s, r) => s + share(r, have(r)), 0)
// shown as 99.9 until every line is full
export const shown = p => p >= 100 - 1e-9 ? "100" : (Math.floor(Math.min(p, 99.9) * 10) / 10).toFixed(1).replace(/\.0$/, "")

// The lines closest to paying out, for what they're worth. Not the story, which has its own page, or the ones that are a single sum of money.
export const quickest = (groups, have, n = 3) => groups.flatMap(g => g.rows).filter(r => r.fill !== "missions" && r.need > 1 && have(r) < r.need)
  .map(r => ({ r, left: r.need - Math.max(0, have(r)) })).sort((a, b) => b.r.pct / b.left - a.r.pct / a.left).slice(0, n)

// Stops for an evening: from `at`, always the closest thing that still counts, until the time is up. Two minutes at each
// stop and a kilometre a minute between them, as the crow flies. `sets` is [{ left, items }]: how many of a set still count.
export const STOP_MIN = 2, KM_MIN = 1, MOST = 60
export function plan(sets, at, minutes, metresPerUnit) {
  const left = sets.map(s => ({ left: s.left, items: s.items.slice() })), out = []
  let t = 0, p = at
  while (out.length < MOST) {
    let best = null
    for (const s of left) if (s.left > 0) for (const i of s.items) { const d = Math.hypot(i.x - p.x, i.y - p.y); if (!best || d < best.d - 1e-9 || (Math.abs(d - best.d) <= 1e-9 && i.id < best.i.id)) best = { d, i, s } }
    if (!best) break
    const cost = STOP_MIN + best.d * metresPerUnit / 1000 / KM_MIN
    if (t + cost > minutes + 1e-9) break
    t += cost; p = best.i; out.push(best.i); best.s.left--; best.s.items = best.s.items.filter(i => i !== best.i)
  }
  return { stops: out, minutes: Math.round(t) }
}
