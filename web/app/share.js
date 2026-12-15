// Links that carry a run or a mission. Nothing is stored on a server: the stops are in the link itself, five letters each.
// A link is untrusted: it's checked, capped, shown, and saved only when the player taps Keep.
// Swift twin: Run in apple/Flamingo/Share.swift. Pure, so the tests can hold both to the same codes.
const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_", LEN = 5
export const MAX_STOPS = 60, MAX_NAME = 60, MAX_NOTE = 300, MAX_FROM = 30

// FNV-1a (started at 5381: the usual start gives two of our ids one code), folded to 30 bits. tests/share.test.mjs fails if two ids that ever shipped get the same code.
export function code(id) {
  let h = 5381
  for (const b of new TextEncoder().encode(id)) h = Math.imul(h ^ b, 16777619) >>> 0
  h = (h ^ h >>> 30) & 0x3fffffff
  return [24, 18, 12, 6, 0].map(s => A[h >> s & 63]).join("")
}
export const encodeRun = ids => ids.slice(0, MAX_STOPS).map(code).join("")
// -> { ids, lost }: the stops this map knows, in order and once each, and how many it doesn't. null when it isn't a run.
export function decodeRun(text, known) {
  if (typeof text !== "string" || !text || text.length % LEN || text.length > MAX_STOPS * LEN || !/^[\w-]+$/.test(text)) return null
  const by = new Map([...known].map(id => [code(id), id])), all = text.match(/.{5}/g), ids = [...new Set(all.map(c => by.get(c)).filter(Boolean))]
  return ids.length ? { ids, lost: new Set(all.filter(c => !by.has(c))).size } : null
}

const clean = (s, n) => [...String(s || "").replace(/[\u0000-\u001f\u007f​-‏‪-‮⁦-⁩]+/g, " ").trim()].slice(0, n).join("")
// a mission: one of your pins sent to someone, with where it is, its name, a line from you, and your first name
export function encodeMission(p) {
  const words = [clean(p.name, MAX_NAME), clean(p.note, MAX_NOTE), clean(p.from, MAX_FROM)]
  while (words.length > 1 && !words.at(-1)) words.pop()
  return [Math.round(p.x * 10), Math.round(p.y * 10), ...words.map(encodeURIComponent)].join("/")
}
export function decodeMission(text, size) {
  const [x, y, ...words] = String(text).split("/")
  if (!/^\d{1,6}$/.test(x) || !/^\d{1,6}$/.test(y) || x / 10 > size[0] || y / 10 > size[1]) return null
  try { const [name, note, from] = [MAX_NAME, MAX_NOTE, MAX_FROM].map((n, i) => clean(decodeURIComponent(words[i] || ""), n)); return { x: x / 10, y: y / 10, name, note, from } } catch { return null }
}

// The email for a wrong pin, with everything needed to fix it. `to` is where the player says it belongs.
export function reportMail(p, { what, to, metres, version, note }) {
  const at = q => `${q.x.toFixed(1)}, ${q.y.toFixed(1)}`
  const lines = [`Pin: ${p.name} (${p.id})`, `Problem: ${what}`, p.x == null ? "Now: not on the map" : `Now: ${at(p)}`, ...(to ? [`Should be: ${at(to)}${metres ? ` (${metres} m away)` : ""}`] : []), `Flamingo ${version}`, "", clean(note, 500)]
  return `mailto:info@jaybulb.com?subject=${encodeURIComponent(`Wrong pin: ${p.name}`)}&body=${encodeURIComponent(lines.join("\n").trim() + "\n")}`
}
