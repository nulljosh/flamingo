// Flamingo: a map of Leonida. One data file (data/leonida.json), drawn as SVG, with pins as HTML so they stay one size
// at any zoom. Two tabs (Map, Settings), a search button, and one sheet that shows search, a place, or a list.
import { search, norm } from "./search.js"
import { estimate, missionsDone, STORY_SHARE } from "./story.js"
import { total, shown, quickest, plan } from "./hundred.js"
import { createClient } from "./spark.js"
import { reconcile, toRow } from "./sync.js"
import { tour, pathLength, closest } from "./route.js"
import { encodeRun, decodeRun, reportMail, MAX_STOPS, encodeMission, decodeMission } from "./share.js"
import { tr, count, many, num, short, translate, spotName, lang, LANGS } from "./words.js"

const $ = s => document.querySelector(s)
const esc = s => String(s ?? "").replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c])
const icon = id => `<svg class="i"><use href="#i-${id.replace("set:", "")}"/></svg>`
const disc = id => `<span class="ic">${icon(id)}</span>`   // as on the pins, so the chips are the map's key
const NS = "http://www.w3.org/2000/svg"

// the page's own words are in English; put them in the language that's on
document.documentElement.lang = lang
for (const e of document.querySelectorAll("[aria-label]")) e.setAttribute("aria-label", tr(e.getAttribute("aria-label")))
for (const id of ["tabMap", "tabStory", "tabSettings"]) $(`#${id}`).lastChild.textContent = tr($(`#${id}`).textContent.trim())
document.documentElement.style.setProperty("--next", JSON.stringify(tr("Next up:").replace(":", "")))
const load = () => fetch("../data/leonida.json?v=27").then(r => r.ok ? r.json() : Promise.reject(r.status))
const data = translate(await load().catch(() => new Promise(r => setTimeout(r, 1500)).then(load)).catch(() => {
  // without its data there's no map: say so, with a way to try again, instead of an empty page
  const n = document.createElement("div"); n.className = "hint glass"; n.setAttribute("role", "alert")
  n.innerHTML = `<b>${tr("The map didn't load")}</b><p><span>${tr("Check your connection, then try again.")}</span></p><button class="act on">${tr("Try again")}</button>`
  n.querySelector("button").onclick = () => location.reload(); document.body.append(n)
  return new Promise(() => {})
}))
const cat = Object.fromEntries(data.categories.map(c => [c.id, c]))
const region = Object.fromEntries(data.regions.map(r => [r.id, r]))
const place = Object.fromEntries(data.places.map(p => [p.id, p]))
const mission = Object.fromEntries(data.missions.map(m => [m.id, m]))
const coll = Object.fromEntries(data.collectibles.map(c => [c.id, c]))
const pinned = data.places.filter(p => p.x != null)
const mapCats = data.categories.filter(c => pinned.some(p => p.cat === c.id))
// a category with its own tick (robberies: "Hit") is a full list to work through, so it counts shops that have no pin yet
const tally = id => { const t = cat[id]?.tick, items = (t ? data.places : pinned).filter(p => p.cat === id); return { items, seen: items.filter(p => st.visited[p.id]).length, word: t ? many(t.done) : tr("visited") } }
// Collectibles with known spots. Each is a pin like any place, in a category of its own ("set:" and the set's id), and its tick
// is kept with the visited places under an id like "fl:001", so accounts merge it one by one. A count typed in by hand still
// stands: whichever is higher shows.
for (const c of data.collectibles) if (c.pre) cat[`set:${c.id}`] = { id: `set:${c.id}`, name: c.name, one: c.one, color: "#ff9500", tick: { todo: tr("Mark found"), done: tr("Found") } }
// Shops and services: more sets of pins, off the map until asked for. Most have no tick, because you never finish a gas station.
const layer = Object.fromEntries(data.layers.map(l => [l.id, l]))
for (const l of data.layers) cat[`set:${l.id}`] = { id: `set:${l.id}`, name: l.name, one: l.one, color: l.color, ...(l.tick ? { tick: l.tick } : { plain: true }) }
cat.service = { id: "service", name: tr("Shops & services"), one: tr("Service"), color: "#0a84ff" }
// Races, hideouts, safes and so on work the same way, but most have a tick, because you can finish them.
cat.todo = { id: "todo", name: tr("Things to do"), one: tr("Thing to do"), color: "#d6246e" }
const todoGroup = new Set(data.layerGroups.filter(g => g.todo).map(g => g.id)), isTodo = l => todoGroup.has(l.group)
const kinds = todo => data.layers.filter(l => isTodo(l) === todo && (!l.spoiler || st.spoilers))
const seenIn = l => (sets[l.id] || []).filter(p => st.visited[p.id]).length
const setType = id => coll[id] ? "collectible" : "layer"
const hasPins = v => v.type === "layer" || v.type === "collectible" && !!coll[v.id].pre
const sets = {}   // set id: its pins, once items.json has loaded
const ticked = c => c.pre ? Object.keys(st.visited).filter(k => k.startsWith(c.pre + ":")).length : 0
const foundOf = c => Math.min(c.total, Math.max(st.found[c.id] || 0, ticked(c)))   // totals were corrected after launch, so an old count can be too high
const countBy = (c, k) => { st.found[c.id] = Math.max(ticked(c), Math.min(c.total, foundOf(c) + k)); save() }
const huntPins = () => filter?.startsWith("set:") && !hits && !trip ? sets[filter.slice(4)] || [] : null
async function loadSets(file, wait = 3000) {
  const r = await fetch(`../data/${file}.json?v=27`).then(r => r.ok ? r.json() : null).catch(() => null)
  if (!r) { setTimeout(() => loadSets(file, Math.min(60000, wait * 2)), wait); return }
  for (const s of r.sets) {
    const note = (coll[s.id] || layer[s.id]).note
    // a row with a place's id is that place: one pin, one card
    sets[s.id] = s.items.map(([id, x, y, region, name]) => place[id] || (place[id] = { id, name: spotName(name), en: name, cat: `set:${s.id}`, set: s.id, region, x, y, tag: "guide", note }))
  }
  if (file === "spots") data.spots = r.sets.flatMap(s => sets[s.id].filter(p => p.set))   // for search
  const v = top()
  const away = document.body.classList.contains("on-page")   // in Story or Settings; the sheet comes back with the map
  if (away) return
  if (v && hasPins(v) && r.sets.some(s => s.id === v.id)) { showSheet(); zoomToSet(v.id) }
  else if (v?.type === "run") drawRun(v)
  else if (v?.type === "place" && file === "spots") drawPlace(v)   // its "Handy nearby" was waiting for these
  else if (v?.type === "search" && file === "spots") drawSearch(v)
  else if (v?.type === "pin" && file === "spots") {   // beside its name and note, which may be being typed
    const pin = (st.pins || []).find(p => p.id === v.id)
    if (pin) { body.querySelector(".fine").insertAdjacentHTML("beforebegin", todoHTML(pin) + handyHTML(pin)); wire() }
  }
  else if (!v && location.hash.startsWith("#place/")) route()   // a link to one of them, opened before they loaded
  queue()
}
const toggleVisit = id => { st.visited[id] ? delete st.visited[id] : st.visited[id] = Date.now(); save(); queue() }

// ---------- settings and progress, kept on this device ----------
const VERSION = "10.2.0"
let hits = null   // place ids matching the search, shown as lettered pins while the search is open
let trip = null   // a planned run: { region, ids } in order, shown as numbered pins joined by a line
const KEY = "flamingo.v1"
const DEF = { fav: {}, pins: [], run: [], me: "", recentQ: [], recentP: [], hinted: false, savePct: "", theme: "system", labels: true, regions: false, cluster: true, contrast: false, spoilers: false, hideVisited: false, hidden: [], on: [], visited: {}, done: {}, found: {} }
const st = (() => { try { return { ...DEF, ...JSON.parse(localStorage.getItem(KEY) || "{}") } } catch { return { ...DEF } } })()
const save = (progress = true) => {
  if (progress && acct.user) { st.dirty = true; changes++; schedulePush() }
  try { localStorage.setItem(KEY, JSON.stringify(st)); unsaved = false } catch { if (!unsaved) { unsaved = true; warnUnsaved() } }
}
let unsaved = false
// a full or blocked store would lose ticks without a word
function warnUnsaved() {
  const n = document.createElement("div"); n.className = "hint glass unsaved"; n.setAttribute("role", "alert")
  n.innerHTML = `<b>${tr("Your progress isn't being saved")}</b><p><span>${tr("This browser is out of space or blocks storage.")} ${tr(acct.user ? "Ticks still go to your account." : "Sign in from Settings to keep your ticks.")}</span></p><button class="act on">OK</button>`
  n.querySelector("button").onclick = () => n.remove(); document.body.appendChild(n)
}

// ---------- accounts: sign in with email to keep progress on every device (api.jaybulb.com, table flamingo_progress) ----------
// ?api=http://localhost:8787 points a QA run at a local API; any other host is ignored, so a link can't send tokens elsewhere
const apiParam = (() => { try { const u = new URL(new URLSearchParams(location.search).get("api")); return ["localhost", "127.0.0.1"].includes(u.hostname) ? u.origin : null } catch { return null } })()
const sb = createClient(apiParam || "https://api.jaybulb.com")
const acct = { user: null, mode: "out", msg: "", busy: false, syncedAt: 0 }
let pushTimer = 0, changes = 0
function schedulePush() { clearTimeout(pushTimer); pushTimer = setTimeout(pushProgress, 1500) }
const progress = () => structuredClone({ visited: st.visited, done: st.done, found: st.found, savePct: st.savePct, fav: st.fav || {}, pins: st.pins || [] })
// One sync at a time: read the account, merge it with this device, send the result if there is anything to send.
let syncing = null
const pushProgress = () => syncing ||= syncOnce().finally(() => { syncing = null; if (acct.user && !acct.failed && st.dirty) schedulePush(); refreshAcct() })
const pullProgress = pushProgress
async function syncOnce() {
  const uid = acct.user?.id, gone = () => acct.user?.id !== uid
  if (!uid) return
  const { data: rows, error } = await sb.from("flamingo_progress").select("*")
  if (gone()) return
  acct.failed = !!error
  if (error) return
  const r = reconcile(st, rows?.[0] || null), was = JSON.stringify(progress())
  Object.assign(st, r.progress)
  const sent = progress(), n = changes
  if (JSON.stringify(sent) !== was) {   // something came down: redraw, but never under a field being typed in
    queue()
    if (document.body.classList.contains("on-story") && document.activeElement?.id !== "pct") drawStory()
  }
  if (r.push) {
    st.dirty = true
    const { error } = await sb.from("flamingo_progress").upsert(toRow(uid, sent), { onConflict: "id" })
    if (gone()) return
    acct.failed = !!error
    if (error) return
  }
  st.base = sent; st.dirty = changes !== n; st.linked = true; acct.syncedAt = Date.now()
  try { localStorage.setItem(KEY, JSON.stringify(st)) } catch {}
}
function refreshAcct() { if (document.body.classList.contains("on-settings")) drawSettings() }
sb.auth.onAuthStateChange((event, session) => {
  acct.user = session?.user || null
  if (event === "PASSWORD_RECOVERY") { acct.mode = "reset"; setTab("settings") }
  else acct.mode = acct.user ? "in" : (acct.mode === "form" ? "form" : "out")
  if (acct.user && ["SIGNED_IN", "INITIAL_SESSION", "USER_UPDATED"].includes(event)) pullProgress()
  if (!acct.user) { st.linked = false; st.dirty = false; delete st.base }
  refreshAcct()
})
const catchUp = () => { if (acct.user) pushProgress() }
addEventListener("focus", catchUp); addEventListener("online", catchUp)
function acctHTML() {
  const m = acct.msg ? `<p class="acct-msg">${esc(acct.msg)}</p>` : ""
  if (acct.mode === "in") {
    const ago = acct.syncedAt ? Math.max(0, Math.round((Date.now() - acct.syncedAt) / 60000)) : null
    return `<div class="row"><span class="ic" style="--c:var(--pink)">${icon("people")}</span><span class="t"><b>${esc(acct.user.email)}</b><small>${acct.failed ? tr("Couldn't sync. It retries when you're back online.") : st.dirty ? tr("Syncing…") : ago == null ? tr("Signed in") : ago < 1 ? tr("Synced just now") : tr("Synced {n} min ago", { n: ago })}</small></span></div>
      <button class="row link" id="acSync"><span class="t"><b>${tr("Sync now")}</b></span></button>
      <button class="row link" id="acOut"><span class="t"><b>${tr("Sign out")}</b></span></button>
      <button class="row danger" id="acDel"><span class="t"><b>${tr("Delete account")}</b></span></button>${m}`
  }
  if (acct.mode === "form" || acct.mode === "reset") {
    const reset = acct.mode === "reset"
    return `<form class="acct-form" id="acForm">
      ${reset ? "" : `<input id="acEmail" type="email" autocomplete="email" placeholder="${tr("Email")}" required>`}
      <input id="acPass" type="password" autocomplete="${reset ? "new-password" : "current-password"}" placeholder="${tr(reset ? "New password" : "Password")}" minlength="8" required>
      <div class="acct-btns">${reset ? `<button class="act on wide" type="submit" data-do="reset">${tr("Set new password")}</button>` : `<button class="act on" type="submit" data-do="in">${tr("Sign in")}</button><button class="act" type="submit" data-do="up">${tr("Create account")}</button>`}</div>
      ${reset ? "" : `<button class="acct-link" type="button" id="acForgot">${tr("Forgot password?")}</button>`}${m}</form>`
  }
  return `<button class="row" id="acOpen"><span class="ic" style="--c:var(--pink)">${icon("people")}</span><span class="t"><b>${tr("Sign in or create an account")}</b><small>${tr("Keep your progress on every device")}</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button>${m}`
}
function wireAcct(root) {
  const set = (o) => { Object.assign(acct, o); drawSettings() }
  root.querySelector("#acOpen")?.addEventListener("click", () => set({ mode: "form", msg: "" }))
  root.querySelector("#acSync")?.addEventListener("click", () => pushProgress())
  root.querySelector("#acOut")?.addEventListener("click", async () => { await sb.auth.signOut(); set({ mode: "out", msg: tr("Signed out. Your progress stays on this device.") }) })
  const del = root.querySelector("#acDel")
  del?.addEventListener("click", async () => {
    if (!del.dataset.armed) { del.dataset.armed = 1; del.querySelector("b").textContent = tr("Tap again to delete your account"); return }
    const { error } = await sb.auth.deleteAccount(); set({ mode: "out", msg: error ? error.message : tr("Account deleted. Your progress stays on this device.") })
  })
  root.querySelector("#acForgot")?.addEventListener("click", async () => {
    const email = root.querySelector("#acEmail").value.trim(); if (!email) return set({ msg: tr("Type your email first.") })
    await sb.auth.resetPasswordForEmail(email, { redirectTo: `${location.origin}/app/#settings` }); set({ msg: tr("If that email has an account, a reset link is on its way.") })
  })
  const form = root.querySelector("#acForm")
  form?.addEventListener("submit", async e => {
    e.preventDefault(); const what = e.submitter?.dataset.do || "in"
    const email = root.querySelector("#acEmail")?.value.trim(), password = root.querySelector("#acPass").value
    form.querySelectorAll("button").forEach(b => b.disabled = true)
    let r
    if (what === "in") r = await sb.auth.signInWithPassword({ email, password })
    else if (what === "up") r = await sb.auth.signUp({ email, password, options: { emailRedirectTo: `${location.origin}/app/#settings` } })
    else r = await sb.auth.updateUser({ password })
    if (r.error) return set({ msg: r.error.message || tr("That didn't work. Try again.") })
    if (what === "up") return set({ mode: "form", msg: tr("Check your email to confirm, then sign in here.") })
    set({ mode: "in", msg: what === "reset" ? tr("Password changed.") : "" })
  })
}
const dark = matchMedia("(prefers-color-scheme: dark)")
const applyTheme = () => { document.documentElement.dataset.theme = st.theme === "system" ? (dark.matches ? "dark" : "light") : st.theme }
dark.addEventListener("change", applyTheme); applyTheme()

// ---------- geometry: smooth polygons the same way every app does (Catmull-Rom to cubic Bézier) ----------
function smooth(pts, closed = true, t = .5) {
  const n = pts.length, P = i => closed ? pts[(i + n) % n] : pts[Math.max(0, Math.min(n - 1, i))]
  let d = `M${pts[0][0]},${pts[0][1]}`
  for (let i = 0; i < (closed ? n : n - 1); i++) {
    const p0 = P(i - 1), p1 = P(i), p2 = P(i + 1), p3 = P(i + 2)
    const c1 = [p1[0] + (p2[0] - p0[0]) * t / 3, p1[1] + (p2[1] - p0[1]) * t / 3]
    const c2 = [p2[0] - (p3[0] - p1[0]) * t / 3, p2[1] - (p3[1] - p1[1]) * t / 3]
    d += `C${c1[0].toFixed(1)},${c1[1].toFixed(1)} ${c2[0].toFixed(1)},${c2[1].toFixed(1)} ${p2[0]},${p2[1]}`
  }
  return closed ? d + "Z" : d
}
const el = (tag, attrs, parent) => { const e = document.createElementNS(NS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); parent?.appendChild(e); return e }

function drawWorld() {
  const w = $("#world"), m = data.map
  const defs = el("defs", {}, w)
  const clip = el("clipPath", { id: "landclip" }, defs)
  const landD = smooth(m.land), islandD = m.islands.map(i => smooth(i.pts)).join("")
  el("path", { d: landD + islandD }, clip)
  m.keys.forEach(([cx, cy, rx, ry, r]) => el("ellipse", { cx, cy, rx, ry, transform: `rotate(${r} ${cx} ${cy})` }, clip))
  // terrain patterns: forest dots in the park, marsh ticks in the Grassrivers
  const forest = el("pattern", { id: "forest", width: 14, height: 14, patternUnits: "userSpaceOnUse" }, defs)
  el("circle", { cx: 4, cy: 4, r: 1.6, fill: "#34c759", opacity: .35 }, forest); el("circle", { cx: 11, cy: 10, r: 1.3, fill: "#34c759", opacity: .3 }, forest)
  const marsh = el("pattern", { id: "marsh", width: 16, height: 12, patternUnits: "userSpaceOnUse" }, defs)
  el("path", { d: "M2 8h5M10 3h4", stroke: "#00a29a", "stroke-width": 1, opacity: .4, "stroke-linecap": "round" }, marsh)

  el("path", { class: "shore", d: landD + islandD }, w)
  el("path", { class: "land", d: landD }, w)
  m.islands.forEach(i => el("path", { class: "land", d: smooth(i.pts) }, w))
  m.keys.forEach(([cx, cy, rx, ry, r]) => el("ellipse", { class: "land", cx, cy, rx, ry, transform: `rotate(${r} ${cx} ${cy})` }, w))
  const tint = el("g", { "clip-path": "url(#landclip)" }, w)
  // land cover: forest in the park, wetland in the Grassrivers, farmland round the lake, city grey in Vice City
  const cover = { "mount-kalaga": "forest", grassrivers: "wetland", ambrosia: "farm", "vice-city": "city" }
  data.regions.forEach(r => cover[r.id] && el("polygon", { class: `cover ${cover[r.id]}`, points: r.poly.join(" ") }, tint))
  data.regions.forEach(r => el("polygon", { class: "region", points: r.poly.join(" "), fill: r.color }, tint))
  el("polygon", { class: "terrain", points: region["mount-kalaga"].poly.join(" "), fill: "url(#forest)" }, tint)
  el("polygon", { class: "terrain", points: region.grassrivers.poly.join(" "), fill: "url(#marsh)" }, tint)
  // built-up areas around the towns
  m.towns.forEach(([cx, cy, rx, ry]) => el("ellipse", { class: "urban", cx, cy, rx, ry, opacity: .9 }, tint))
  data.regions.forEach(r => el("polygon", { class: "region-edge", points: r.poly.join(" "), fill: "none" }, tint))
  m.lakes.forEach(l => el("path", { class: "lake", d: smooth(l.pts) }, w))
  el("g", { id: "streets" }, w)
  el("path", { id: "route", class: "route", d: "" }, w)
  const roads = el("g", {}, w)
  m.roads.forEach(r => el("path", { class: "road-edge", d: smooth(r.pts, false) }, roads))
  m.roads.forEach(r => el("path", { class: "road", d: smooth(r.pts, false) }, roads))
}

// Real streets and highways, traced from the GTADB tiles. They load after the map. One path per square of the map, so the
// browser can skip the ones off screen.
async function drawStreets(wait = 4000) {
  const r = await fetch("../data/streets.json?v=27").then(r => r.ok ? r.json() : null).catch(() => null)
  if (!r) { setTimeout(() => drawStreets(Math.min(60000, wait * 2)), wait); return }   // a dropped connection: try again, less and less often
  for (const [k, cls] of [["streets", "street"], ["highways", "highway"]]) {
    const cells = {}
    for (const l of r[k]) { const c = `${Math.floor(l[0] / 1500)},${Math.floor(l[1] / 1500)}`; cells[c] = (cells[c] || "") + `M${l[0]} ${l[1]}l${l.slice(2).join(" ")}` }
    for (const d of Object.values(cells)) el("path", { class: cls, d, transform: "scale(.1)" }, $("#streets"))
  }
}

// ---------- the view: scale and translate, pan, pinch, wheel, fling ----------
const mapEl = $("#map"), world = $("#world")
const view = { s: 1, x: 0, y: 0 }
let fitS = 1
const MIN_ZOOM = .45   // times the scale that fits all of Leonida: small enough to fit it above a phone's card
const size = () => ({ w: mapEl.clientWidth, h: mapEl.clientHeight })
// the land's bounds, islands and Keys included, so the fit fills the screen with land rather than sea
const B = (() => { const pts = [...data.map.land, ...data.map.islands.flatMap(i => i.pts)]; const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]); return { x0: Math.min(...xs) - 20, y0: Math.min(...ys) - 20, x1: Math.max(...xs) + 20, y1: Math.max(...ys) + 30 } })()
function fitView(pad = { t: 64, b: 104, l: 8, r: 8 }) {
  const { w, h } = size(), bw = B.x1 - B.x0, bh = B.y1 - B.y0
  const wide = w >= 900 && document.body.classList.contains("sheet-open")
  const L = wide ? 410 : pad.l
  const s = Math.min((w - L - pad.r) / bw, (h - pad.t - pad.b) / bh)
  return { s, x: L + (w - L - pad.r - bw * s) / 2 - B.x0 * s, y: pad.t + (h - pad.t - pad.b - bh * s) / 2 - B.y0 * s }
}
function clamp(v) {
  const { w, h } = size(), [W, H] = data.size
  v.s = Math.min(Math.max(v.s, fitS * MIN_ZOOM), fitS * 14)
  // the map may slide until its edge reaches a fifth of the screen, so pins near the coast can clear the sheet
  v.x = Math.min(Math.max(v.x, w * .2 - W * v.s), w * .8)
  v.y = Math.min(Math.max(v.y, h * .2 - H * v.s), h * .8)
  return v
}
let raf = 0
const queue = () => { if (!raf) raf = requestAnimationFrame(() => { raf = 0; render() }) }
function setView(v) { Object.assign(view, clamp({ ...view, ...v })); queue() }
let anim = 0
function animateTo(t, ms = 420) {
  cancelAnimationFrame(anim)
  const from = { ...view }, to = clamp({ ...view, ...t }), t0 = performance.now()
  const ease = k => 1 - Math.pow(1 - k, 3)
  const step = now => {
    const k = Math.min(1, (now - t0) / ms), e = ease(k)
    // zoom in log space so it feels even
    const s = Math.exp(Math.log(from.s) + (Math.log(to.s) - Math.log(from.s)) * e)
    // keep the world point under the centre moving in a straight line
    const { w, h } = size()
    const cx0 = (w / 2 - from.x) / from.s, cy0 = (h / 2 - from.y) / from.s, cx1 = (w / 2 - to.x) / to.s, cy1 = (h / 2 - to.y) / to.s
    const cx = cx0 + (cx1 - cx0) * e, cy = cy0 + (cy1 - cy0) * e
    Object.assign(view, { s, x: w / 2 - cx * s, y: h / 2 - cy * s }); render()
    if (k < 1) anim = requestAnimationFrame(step)
  }
  anim = requestAnimationFrame(step)
}
function zoomAt(f, px, py, animate = false) {
  const s = Math.min(Math.max(view.s * f, fitS * MIN_ZOOM), fitS * 14), k = s / view.s
  const t = { s, x: px - (px - view.x) * k, y: py - (py - view.y) * k }
  animate ? animateTo(t, 280) : setView(t)
}
// centre a world point, leaving room for the sheet
function focus(x, y, s = Math.max(view.s, fitS * 3.2)) {
  const { w, h } = size(), wide = w >= 900
  const cx = wide ? 410 + (w - 410) / 2 : w / 2
  const cy = wide ? h / 2 : sheetH() ? (76 + h - sheetH() - 92) / 2 : h * .32   // halfway between the chips and the sheet
  animateTo({ s, x: cx - x * s, y: cy - y * s })
}
const sheetH = () => sheet.classList.contains("open") ? sheet.offsetHeight : 0

const ptrs = new Map()
let gesture = null, moved = false, vel = { x: 0, y: 0, t: 0 }
mapEl.addEventListener("pointerdown", e => {
  if (e.target.closest(".pin, .cluster, .rcard")) return
  cancelAnimationFrame(anim); cancelAnimationFrame(fling)
  mapEl.setPointerCapture(e.pointerId)
  ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY })
  moved = false; startGesture()
  clearTimeout(pressTimer)
  if (ptrs.size === 1) pressTimer = setTimeout(() => { if (!moved && ptrs.size === 1) { pressed = true; dropPin(e.clientX, e.clientY) } }, 550)
})
let pressTimer = 0, pressed = false
mapEl.addEventListener("contextmenu", e => {   // Android fires this on a long-press too, so it must not drop a second pin
  e.preventDefault(); clearTimeout(pressTimer)
  if (pressed) return
  if (ptrs.size) pressed = true
  dropPin(e.clientX, e.clientY)
})
// your own pin, where you pressed: kept in st.pins (and synced with an account)
function dropPin(cx, cy) {
  const x = Math.round((cx - view.x) / view.s), y = Math.round((cy - view.y) / view.s)
  const pin = { id: `u${Date.now().toString(36)}`, name: tr("My pin"), note: "", x, y, at: Date.now() }
  st.pins = [...(st.pins || []), pin]; save(); queue()
  navigator.vibrate?.(10)
  stack.length = 0; push({ type: "pin", id: pin.id, fresh: true })
  focus(x, y, view.s)   // keep the new pin above its sheet
}
function startGesture() {
  const p = [...ptrs.values()]
  if (p.length === 1) gesture = { kind: "pan", x0: p[0].x, y0: p[0].y, vx: view.x, vy: view.y }
  else if (p.length >= 2) {
    const [a, b] = p, d = Math.hypot(a.x - b.x, a.y - b.y), cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2
    gesture = { kind: "pinch", d0: d, cx0: cx, cy0: cy, v: { ...view } }
  }
}
mapEl.addEventListener("pointermove", e => {
  if (!ptrs.has(e.pointerId)) return
  const prev = ptrs.get(e.pointerId)
  ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY })
  const p = [...ptrs.values()]
  if (gesture?.kind === "pan" && p.length === 1) {
    const dx = p[0].x - gesture.x0, dy = p[0].y - gesture.y0
    if (Math.hypot(dx, dy) > 6) clearTimeout(pressTimer)
    if (Math.hypot(dx, dy) > 4) { moved = true; mapEl.classList.add("drag") }
    const now = performance.now(), dt = Math.max(1, now - vel.t)
    vel = { x: (e.clientX - prev.x) / dt, y: (e.clientY - prev.y) / dt, t: now }
    setView({ x: gesture.vx + dx, y: gesture.vy + dy })
  } else if (gesture?.kind === "pinch" && p.length >= 2) {
    moved = true
    const [a, b] = p, d = Math.hypot(a.x - b.x, a.y - b.y), cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2
    const g = gesture.v, s = Math.min(Math.max(g.s * d / gesture.d0, fitS * MIN_ZOOM), fitS * 14), k = s / g.s
    setView({ s, x: cx - (gesture.cx0 - g.x) * k, y: cy - (gesture.cy0 - g.y) * k })
  }
})
let fling = 0, lastTap = 0
const end = e => {
  if (!ptrs.has(e.pointerId)) return
  clearTimeout(pressTimer)
  if (pressed) { pressed = false; ptrs.delete(e.pointerId); gesture = null; return }
  ptrs.delete(e.pointerId); mapEl.classList.remove("drag")
  if (ptrs.size) { startGesture(); return }
  if (gesture?.kind === "pan" && moved && performance.now() - vel.t < 60) {
    let vx = vel.x * 16, vy = vel.y * 16
    const step = () => { vx *= .93; vy *= .93; setView({ x: view.x + vx, y: view.y + vy }); if (Math.hypot(vx, vy) > .4) fling = requestAnimationFrame(step) }
    fling = requestAnimationFrame(step)
  }
  if (!moved && e.type === "pointerup") {
    const now = performance.now()
    if (now - lastTap < 300) { zoomAt(2, e.clientX, e.clientY, true); lastTap = 0 }
    else { lastTap = now; if (top()?.type === "place" || top()?.type === "list") closeSheet() }
  }
  gesture = null
}
mapEl.addEventListener("pointerup", end); mapEl.addEventListener("pointercancel", end)
mapEl.addEventListener("wheel", e => {
  e.preventDefault(); cancelAnimationFrame(anim)
  const mouseWheel = e.deltaMode !== 0 || (!e.deltaX && Number.isInteger(e.deltaY) && Math.abs(e.deltaY) >= 50)
  if (e.ctrlKey || mouseWheel) zoomAt(Math.exp(-e.deltaY * (e.ctrlKey ? .012 : .0022)), e.clientX, e.clientY)
  else setView({ x: view.x - e.deltaX, y: view.y - e.deltaY })
}, { passive: false })
addEventListener("keydown", e => {
  if (document.body.classList.contains("on-page") || e.target.closest("input, textarea") || e.metaKey || e.ctrlKey) return
  if (e.key.startsWith("Arrow") && e.target.closest("#sheet, #chips")) return   // there they scroll
  const { w, h } = size()
  if (e.key === "+" || e.key === "=") zoomAt(1.6, w / 2, h / 2, true)
  else if (e.key === "-") zoomAt(1 / 1.6, w / 2, h / 2, true)
  else if (e.key === "/" ) { e.preventDefault(); openSearch() }
  else if (e.key === "Escape") closeSheet()
  else if (e.key.startsWith("Arrow")) { const d = 80; animateTo({ x: view.x + (e.key === "ArrowLeft" ? d : e.key === "ArrowRight" ? -d : 0), y: view.y + (e.key === "ArrowUp" ? d : e.key === "ArrowDown" ? -d : 0) }, 200) }
})
$("#zin").onclick = () => { const { w, h } = size(); zoomAt(1.8, w / 2, h / 2, true) }
$("#zout").onclick = () => { const { w, h } = size(); zoomAt(1 / 1.8, w / 2, h / 2, true) }
$("#fit").onclick = () => animateTo(fitView())

// ---------- keyboard and screen readers ----------
// Pressing something often redraws what it's in. Find the same button again afterwards, so nobody is sent back to the top.
const mark = el => {
  if (!el || el === document.body) return null
  if (el.id) return `#${CSS.escape(el.id)}`
  const d = Object.entries(el.dataset || {}).filter(([k]) => k !== "letter")
  return d.length ? d.map(([k, v]) => `[data-${k.replace(/[A-Z]/g, c => "-" + c.toLowerCase())}="${CSS.escape(v)}"]`).join("") : null
}
const refocus = sel => { const el = sel && document.querySelector(sel); if (el && !el.hidden) el.focus({ preventScroll: true }); return !!el }
addEventListener("click", e => {
  const b = e.target.closest?.("button"), at = mark(b), inside = b?.closest("#sheet") ? "#sheet " : ""
  if (at) setTimeout(() => { if (document.activeElement === document.body) refocus(inside + at) }, 0)
}, true)
// Tab can reach a pin at the edge: move the map to it, where the browser would scroll the whole page instead
mapEl.addEventListener("scroll", () => { mapEl.scrollTop = mapEl.scrollLeft = 0 }, true)
mapEl.addEventListener("focusin", e => {
  if (!e.target.matches(".pin:focus-visible, .cluster:focus-visible")) return
  const r = e.target.getBoundingClientRect(), { w, h } = size(), x = r.x + r.width / 2, y = r.y + r.height / 2, L = w >= 900 && document.body.classList.contains("sheet-open") ? 420 : 24
  const dx = x < L ? L + 60 - x : x > w - 70 ? w - 130 - x : 0, dy = y < 80 ? 140 - y : y > h - 110 ? h - 170 - y : 0
  if (dx || dy) animateTo({ x: view.x + dx, y: view.y + dy }, 200)
})
const say = t => { if ($("#say").textContent !== t) $("#say").textContent = t }   // read out, never seen

// ---------- pins, clusters and labels ----------
const MYPIN = { id: "mypin", name: "My pins", one: tr("My pin"), color: "#ff3d8b", symbol: "mappin" }
cat.mypin = MYPIN
let guest = null   // a mission from a link: on the map while its card is open, kept only if it's accepted
const myPins = () => [...(st.pins || []), ...(guest ? [guest] : [])].map(p => ({ ...p, cat: "mypin", region: null, tag: "mine", mine: true }))
const forget = id => { for (const m of [pinEls, labelEls]) { m.get(id)?.remove(); m.delete(id) } }
let filter = null // a category id from the chips, or null for everything
let selected = null
const pinEls = new Map(), labelEls = new Map(), clusterPool = []
const rlabels = data.regions.map(r => {
  const d = document.createElement("div"); d.className = "rlabel"; d.textContent = r.short; $("#rlabels").appendChild(d)
  const items = pinned.filter(p => p.region === r.id && p.cat !== "people")
  const c = document.createElement("button"); c.className = "rcard glass"; c.style.setProperty("--c", r.color)
  const n = data.places.filter(p => p.region === r.id && p.cat !== "people").length   // the same count as the region's own page
  c.innerHTML = `${esc(r.short)}<span class="n">${n}</span>`; c.setAttribute("aria-label", `${r.name}, ${tr("{n} places. Zoom in.", { n })}`)
  c.onclick = e => { e.stopPropagation(); zoomToItems(items) }
  $("#pins").appendChild(c)
  return { r, d, c }
})
const OVERVIEW = 1.45
const PRIORITY = ["mypin", "district", "safehouse", "landmark", "race", "store", "robbery", "business", "activity", "transport", "nature", "weapons", "waink", "meditation", "vehicle", "people"]
const prio = p => { const i = PRIORITY.indexOf(p.cat); return i < 0 ? 99 : i }   // shops and collectibles come after the places
const onKinds = () => st.on.filter(id => layer[id] && (!layer[id].spoiler || st.spoilers))
let onIds = new Set()   // pins of the layers switched on in the Layers panel
function visible(p) {
  if (p.id === selected) return true
  if (hits) return hits.includes(p.id)
  if (trip) return trip.ids.includes(p.id)
  if (filter?.startsWith("set:")) return !(cat[filter].tick && st.hideVisited && st.visited[p.id])   // the pool is that set already
  if (filter) return p.cat === filter && !(st.hideVisited && st.visited[p.id])
  if (onIds.has(p.id)) return !(st.hideVisited && st.visited[p.id] && (!p.set || cat[p.cat].tick))
  if (p.set) return false
  if (st.hidden.includes(p.cat)) return false
  if (st.hideVisited && st.visited[p.id]) return false
  // people and vehicles sit on top of their place; only show them when asked for
  if (p.cat === "people" || p.cat === "vehicle") return false
  return true
}
function pinEl(p) {
  let b = pinEls.get(p.id)
  if (!b) {
    b = document.createElement("button"); b.className = "pin drop"; b.style.setProperty("--c", cat[p.cat].color)
    b.setAttribute("aria-label", `${p.name}, ${cat[p.cat].one}`); b.innerHTML = icon(p.mine ? "pin" : p.cat)
    b.dataset.pin = p.id; if (p.mine) b.classList.add("mine"); if (p.id === "guest") b.classList.add("guest")
    b.onclick = e => { e.stopPropagation(); if (p.id === "guest") return; p.mine ? (stack.length = 0, push({ type: "pin", id: p.id })) : openPlace(p.id, { fromMap: true }) }
    $("#pins").appendChild(b); pinEls.set(p.id, b)
  }
  return b
}
function labelEl(p) {
  let l = labelEls.get(p.id)
  if (!l) { l = document.createElement("div"); l.className = "plabel" + (p.cat === "district" ? " district" : ""); l.textContent = p.name; $("#plabels").appendChild(l); labelEls.set(p.id, l) }
  return l
}
function render() {
  world.setAttribute("transform", `translate(${view.x},${view.y}) scale(${view.s})`)
  const z = view.s / fitS
  // zoomed out: one card per region instead of a cloud of pins
  const overview = z < OVERVIEW && !filter && !selected && !hits && !trip
  mapEl.classList.toggle("streets-on", z > 1.8)
  mapEl.style.setProperty("--sw", Math.min(5, Math.max(1, z * .4)).toFixed(1))   // streets get wider as you zoom in
  for (const { r, d, c } of rlabels) {
    // placed with the translate property, not transform: CSS applies `scale` outside `transform`, so a scaled pin would move
    d.style.translate = c.style.translate = `calc(${view.x + r.label[0] * view.s}px - 50%) calc(${view.y + r.label[1] * view.s}px - 50%)`
    d.classList.toggle("hide", overview || z > 3.4); c.classList.toggle("hide", !overview)
  }
  onIds = new Set(filter || hits || trip ? [] : onKinds().flatMap(id => (sets[id] || []).map(p => p.id)))
  const pool = hits ? hits.map(id => place[id]) : trip ? trip.ids.map(id => place[id]) : huntPins() || (onIds.size ? [...new Set([...pinned, ...onKinds().flatMap(id => sets[id] || [])])] : pinned), sel = selected && place[selected]
  const list = overview ? [] : [...(sel?.x != null && !pool.includes(sel) ? [...pool, sel] : pool).filter(visible), ...myPins().filter(p => p.id === selected || (filter ? filter === "mypin" : !hits && !trip && !st.hidden.includes("mypin")))].sort((a, b) => trip ? trip.ids.indexOf(a.id) - trip.ids.indexOf(b.id) : prio(a) - prio(b))
  const pos = p => [view.x + p.x * view.s, view.y + p.y * view.s]
  // group pins that would overlap; the selected pin always stands alone
  const groups = [], { w: W, h: H } = size()
  for (const p of list) {
    const [x, y] = pos(p)
    if (p.id !== selected && (x < -40 || y < -40 || x > W + 40 || y > H + 40)) continue   // only what's on screen
    const g = (st.cluster || trip) && !hits && p.id !== selected && groups.find(g => !g.sel && Math.abs(g.x - x) < 30 && Math.abs(g.y - y) < 30)
    if (g) g.items.push(p); else groups.push({ x, y, items: [p], sel: p.id === selected })
  }
  // zoomed all the way in, a group can't split any further: fan it out in a circle
  if (view.s >= fitS * 13.9) for (const g of groups.filter(g => g.items.length > 1)) {
    const n = g.items.length, R = Math.max(24, n * 34 / (2 * Math.PI))
    groups.splice(groups.indexOf(g), 1, ...g.items.map((p, i) => ({ x: g.x + R * Math.sin(2 * Math.PI * i / n), y: g.y - R * Math.cos(2 * Math.PI * i / n), items: [p], sel: false })))
  }
  const shown = new Set(), labels = [], boxesPins = []
  let ci = 0
  for (const g of groups) {
    if (g.items.length === 1) {
      const p = g.items[0], b = pinEl(p); shown.add(p.id)
      b.style.translate = `${g.x}px ${g.y}px`
      b.classList.toggle("sel", p.id === selected); b.classList.toggle("visited", !!st.visited[p.id])
      const told = `${p.name}, ${cat[p.cat].one}${st.visited[p.id] ? `, ${(cat[p.cat].tick?.done || tr("Visited")).toLowerCase()}` : ""}`
      if (b._told !== told) b.setAttribute("aria-label", b._told = told)
      const letter = hits ? String.fromCharCode(65 + hits.indexOf(p.id)) : trip?.ids.includes(p.id) ? String(trip.ids.indexOf(p.id) + 1) : ""
      if (b.dataset.letter !== letter) { b.dataset.letter = letter; b.classList.toggle("lettered", !!letter) }
      b.hidden = false; boxesPins.push([g.x - 16, g.y - 16, g.x + 16, g.y + 16])
      if (st.labels && (z > 2.2 || p.cat === "district" && z > 1.35 || p.id === selected)) labels.push({ p, x: g.x, y: g.y })
    } else {
      let c = clusterPool[ci]
      if (!c) {
        c = document.createElement("button"); c.className = "cluster"; c.innerHTML = "<span></span>"
        c.onclick = e => { e.stopPropagation(); zoomToItems(c._items, trip && innerWidth < 900 ? sheetH() + 110 : 0) }
        $("#pins").appendChild(c); clusterPool.push(c)
      }
      ci++
      const top = g.items[0]
      c._items = g.items; c.hidden = false; c.classList.toggle("many", g.items.length > 9); c.classList.toggle("visited", g.items.every(p => p.set && st.visited[p.id]))
      boxesPins.push([g.x - 20, g.y - 20, g.x + 20, g.y + 20])
      c.style.setProperty("--c", cat[top.cat].color)
      c.style.translate = `${g.x}px ${g.y}px`
      // on a route, a group shows its first stop and a plus: "8+" is stop 8 and more beside it
      const stop = trip ? trip.ids.indexOf(top.id) + 1 : 0
      c.querySelector("span").textContent = stop ? `${stop}+` : g.items.length
      c.setAttribute("aria-label", stop ? tr("Stop {n} and {m} more. Zoom in.", { n: stop, m: g.items.length - 1 }) : tr("{n} places near {x}. Zoom in.", { n: g.items.length, x: top.name }))
    }
  }
  for (; ci < clusterPool.length; ci++) clusterPool[ci].hidden = true
  for (const [id, b] of pinEls) if (!shown.has(id)) { b.hidden = true; b.classList.remove("sel") }
  // a region's name gives way to pins on top of it
  if (!overview) for (const { r, d } of rlabels) {
    const x = view.x + r.label[0] * view.s, y = view.y + r.label[1] * view.s, hw = r.short.length * 5.2 + 4
    if (boxesPins.some(b => x - hw < b[2] && x + hw > b[0] && y - 9 < b[3] && y + 9 > b[1])) d.classList.add("hide")
  }
  // labels right of their pin, or left of it at the screen's edge, skipped where they would collide
  const boxes = [], used = new Set()
  const overlapsPin = (box, own) => boxesPins.some(b => !(own && b[0] === own[0] && b[1] === own[1]) && box[0] < b[2] && box[2] > b[0] && box[1] < b[3] && box[3] > b[1])
  labels.sort((a, b) => (b.p.id === selected) - (a.p.id === selected) || prio(a.p) - prio(b.p))
  for (const { p, x, y } of labels) {
    const l = labelEl(p), w = (l._w ||= p.name.length * (p.cat === "district" ? 7.6 : 7) + 4)
    const gap = p.id === selected ? 28 : 20   // a selected pin is drawn larger
    const left = x + gap + w > size().w - 4 && x - gap - w > 4, lx = left ? x - gap - w : x + gap
    const box = [lx, y - 9, lx + w, y + 9]
    if (boxes.some(b => box[0] < b[2] && box[2] > b[0] && box[1] < b[3] && box[3] > b[1]) || overlapsPin(box, [x - 16, y - 16])) continue
    boxes.push(box); used.add(p.id)
    l.style.transform = left ? `translate3d(${x - gap - 1}px, ${y - 9}px, 0) translateX(-100%)` : `translate3d(${x + gap + 1}px, ${y - 9}px, 0)`; l.hidden = false
  }
  for (const [id, l] of labelEls) if (!used.has(id)) l.hidden = true
}
function zoomToItems(items, bottom = 0, closest = fitS * 14) {
  items = items.filter(p => p.x != null); if (!items.length) return
  const xs = items.map(p => p.x), ys = items.map(p => p.y)
  const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys)
  const { w, h } = size(), pad = bottom > 200 ? 44 : 70,   // less room to spare above a card
    wide = w >= 900 && document.body.classList.contains("sheet-open")
  const L = wide ? 410 : 0, top = 70, avail = h - top - (bottom || 110)
  const s = Math.min((w - L - pad * 2) / Math.max(30, x1 - x0), (avail - pad) / Math.max(30, y1 - y0), closest)
  animateTo({ s, x: L + (w - L) / 2 - (x0 + x1) / 2 * s, y: top + avail / 2 - (y0 + y1) / 2 * s })
}

// ---------- category chips ----------
const CHIPS = ["robbery", "safehouse", "store", "business", "activity", "landmark", "race", "nature", "waink", "weapons", "transport", "vehicle", "people"]
function drawChips() {
  const c = $("#chips")
  const set = filter?.startsWith("set:") ? cat[filter] : null
  c.innerHTML = `<button class="chip all glass${filter ? "" : " on"}" data-c="">${tr("All")}</button>` +
    // 11.x: the rival maps keep "Hide found" on the map, not in Settings: one tap clears what you have done off it
    `<button class="chip hide glass${st.hideVisited ? " on" : ""}" data-hide role="switch" aria-checked="${!!st.hideVisited}">${tr("Hide found")}</button>` +
    (set ? `<button class="chip glass on" data-c="${set.id}" style="--c:${set.color}" aria-label="${esc(tr("{name}. Stop showing them.", { name: set.name }))}">${disc(set.id)}${esc(set.name)}${icon("close")}</button>` : "") +
    `<button class="chip glass" data-c="collectible" style="--c:#ff9500">${disc("collectible")}${tr("Collectibles")}</button>` +
    `<button class="chip glass" data-c="service" style="--c:#0a84ff">${disc("service")}${tr("Services")}</button>` +
    `<button class="chip glass" data-c="todo" style="--c:#d6246e">${disc("todo")}${tr("Things to do")}</button>` +
    CHIPS.filter(id => cat[id] && pinned.some(p => p.cat === id)).map(id => `<button class="chip glass${filter === id ? " on" : ""}" data-c="${id}" style="--c:${cat[id].color}">${disc(id)}${esc(short(cat[id].name))}</button>`).join("")
  if (set) c.scrollLeft = 0   // the chip that takes them off the map is never cut off
  c.querySelectorAll(".chip").forEach(b => b.onclick = () => "hide" in b.dataset ? (st.hideVisited = !st.hideVisited, save(false), applySettings(), drawChips())
    : ["collectible", "service", "todo"].includes(b.dataset.c) ? (stack.length = 0, openList(b.dataset.c)) : setFilter(b.dataset.c || null))
}
// A set's pins, fitted in the map. For shops, stay put when some are already in view: you want the one near you.
function zoomToSet(id) {
  if (!sets[id]) return
  const { w, h } = size(), room = h - (innerWidth < 900 ? sheetH() : 0), L = w >= 900 && document.body.classList.contains("sheet-open") ? 410 : 20,
    near = p => { const x = view.x + p.x * view.s, y = view.y + p.y * view.s; return x > L && y > 70 && x < w - 20 && y < room - 20 }
  if (cat[`set:${id}`].plain && view.s / fitS > OVERVIEW && sets[id].some(near)) return queue()
  zoomToItems(sets[id], innerWidth < 900 ? sheetH() + 116 : 0)
}
// a set's card with its pins on the map; a set without pins is only a counter
function openSet(id) {
  const v = { type: setType(id), id }
  push(v)
  if (hasPins(v)) { filter = `set:${id}`; drawChips(); zoomToSet(id) }
}
function setFilter(id) {
  filter = id === filter ? null : id; drawChips(); queue()
  if (filter) { const items = pinned.filter(p => p.cat === filter); if (items.length) zoomToItems(items) }
}

// ---------- the sheet ----------
const sheet = $("#sheet"), head = $("#sheetHead"), body = $("#sheetBody")
const stack = []
const top = () => stack[stack.length - 1]
let opener = null, seen = null   // what to go back to when the sheet closes, and the card that's open
function push(v) { if (!sheet.classList.contains("open")) opener = mark(document.activeElement); stack.push(v); showSheet() }
function closeSheet() {
  const back = sheet.contains(document.activeElement) || document.activeElement === document.body
  $("#cross")?.remove()
  seen = null; if (back) setTimeout(() => refocus(opener), 0)
  stack.length = 0; selected = null; hits = null; trip = null; if (guest) { guest = null; forget("guest") } drawRouteLine(); sheet.classList.remove("peek"); sheet.classList.remove("open", "full"); document.body.classList.remove("sheet-open")
  history.replaceState(null, "", location.pathname + location.search); queue()
}
function back() { stack.pop(); stack.length ? showSheet() : closeSheet() }
function showSheet() {
  const v = top()
  sheet.classList.add("open"); document.body.classList.add("sheet-open")
  sheet.classList.toggle("full", v.type === "search" || v.type === "list" || v.type === "layers" || ["route", "run", "left", "hundred"].includes(v.type))
  sheet.classList.toggle("set", hasPins(v))
  sheet.classList.toggle("card", ["place", "pin", "go", "report"].includes(v.type) || hasPins(v))   // half height on a phone, so the pin stays in view
  sheet.classList.toggle("bare", v.type !== "search" && stack.length === 1)
  if (v.type !== "search") { hits = null; sheet.classList.remove("peek") }
  if (!stack.some(x => x.type === "route" || x.type === "run")) { trip = null; drawRouteLine() }
  $("#cross")?.remove()
  if (v.type !== "go" && guest) { guest = null; forget("guest") }
  const backBtn = stack.length > 1 ? `<button class="round" id="sBack" aria-label="${tr("Back")}">${icon("back")}</button>` : ""
  const close = `<button class="round" id="sClose" aria-label="${tr("Close")}">${icon("close")}</button>`
  selected = v.type === "place" || v.type === "pin" ? v.id : null
  if (v.type === "search") {
    head.innerHTML = `${backBtn}<label class="field">${icon("search")}<input id="q" type="search" placeholder="${tr("Search Leonida")}" autocomplete="off" spellcheck="false" enterkeyhint="search" value="${esc(v.q || "")}"></label>${close}`
    const q = $("#q"); q.oninput = () => { v.q = q.value; drawSearch(v) }
    q.onfocus = () => sheet.classList.remove("peek")
    q.onkeydown = e => { if (e.key === "Enter" && q.value.trim()) remember("recentQ", q.value.trim(), 6); if (e.key === "Enter" && hits?.length) { q.blur(); showHits() } }
    if (v.focus) { v.focus = false; setTimeout(() => q.focus({ preventScroll: true }), 60) }
    drawSearch(v)
  } else {
    head.innerHTML = `${backBtn}<div style="flex:1"></div>${close}`
    body.scrollTop = 0
    if (v.type === "place") drawPlace(v)
    else if (v.type === "region") drawRegion(v)
    else if (v.type === "mission") drawMission(v)
    else if (v.type === "collectible") drawCollectible(v)
    else if (v.type === "layer") drawLayer(v)
    else if (v.type === "list") drawList(v)
    else if (v.type === "route") drawRoute(v)
    else if (v.type === "run") drawRun(v)
    else if (v.type === "hundred") drawHundred(v)
    else if (v.type === "report") drawReport(v)
    else if (v.type === "left") drawLeft()
    else if (v.type === "layers") drawLayers(v)
    else if (v.type === "pin") drawPin(v)
    else if (v.type === "send") drawSend(v)
    else if (v.type === "go") drawGo(v)
  }
  $("#sBack") && ($("#sBack").onclick = back)
  $("#sClose").onclick = closeSheet
  const hash = v.type === "search" || v.type === "send" ? "" : v.id ? `#${v.type}/${v.id}` : ""
  history.replaceState(null, "", location.pathname + location.search + hash)
  const title = body.querySelector("h2")
  sheet.setAttribute("aria-label", title?.textContent || tr("Search"))
  if (title && v !== seen) { title.tabIndex = -1; title.focus({ preventScroll: true }) }   // a screen reader starts at the card's name
  seen = v
  queue()
}
function openSearch() { if (top()?.type === "search") { $("#q")?.focus(); return } stack.length = 0; push({ type: "search", q: "", focus: true }) }
function remember(list, v, n) { st[list] = [v, ...(st[list] || []).filter(x => x !== v)].slice(0, n); save(false) }
function openPlace(id, { fromMap = false } = {}) {
  const p = place[id]; if (!p) return
  const q = top()?.type === "search" && top().q?.trim()
  if (q) remember("recentQ", q, 6)
  if (layer[p.set] && (!fromMap || filter !== p.cat)) {   // from a list, a search or another card: back goes where you were
    if (fromMap) stack.length = 0
  } else if (p.set) {   // its set stays one step back, with the rest of its pins on the map
    if (filter !== p.cat) { filter = p.cat; drawChips() }
    stack.length = 0; stack.push({ type: setType(p.set), id: p.set })
  } else {
    remember("recentP", id, 6)
    // some places are shops too: from their kind's pins or another card, back goes where you were
    const kind = filter?.startsWith("set:") && sets[filter.slice(4)]?.includes(p) ? filter.slice(4) : null
    if (fromMap) { stack.length = 0; if (kind) stack.push({ type: setType(kind), id: kind }) }
    else if (top()?.type === "place" && !data.layers.some(l => sets[l.id]?.includes(p))) stack.length = 0
  }
  push({ type: "place", id })
  if (p.x != null) focus(p.x, p.y)
}
const missionName = m => st.spoilers && m.name ? m.name : m.name ? tr("Mission {n}", { n: m.n }) : tr("Mission {n} (name withheld)", { n: m.n })
const chapterName = m => tr("Chapter {n}", { n: m.chapter }) + (st.spoilers ? `: ${m.chapterTitle}` : "")
const who = m => m.who.length > 1 ? tr("{a} and {b}", { a: m.who.slice(0, -1).join(", "), b: m.who.at(-1) }) : m.who[0] || tr("Jason or Lucia")
const KIND = { pawn: tr("Pawn shop"), jeweler: tr("Jeweller") }
const where = p => [KIND[p.kind] || cat[p.cat].one, p.region ? region[p.region].name : tr("Location not known yet"), ...(p.x == null && p.region ? [tr("spot not mapped yet")] : [])].join(" · ")
const GTAVIMAP = `<a href="https://jeanropke.github.io/GTAVIMap/" target="_blank" rel="noopener">GTAVIMap</a>`
const row = (attrs, ic, color, title, sub, right = icon("chev").replace('class="i"', 'class="i chev"'), sq = false) =>
  `<button class="row" ${attrs}><span class="ic${sq ? " sq" : ""}" style="--c:${color}">${icon(ic)}</span><span class="t"><b>${title}</b>${sub ? `<small>${sub}</small>` : ""}</span>${right}</button>`
const placeRow = (p, letter = "", sub = where(p)) => row(`data-place="${p.id}"`, p.cat, cat[p.cat].color, (letter ? `<span class="letter">${letter}</span>` : "") + esc(p.name), esc(sub), st.visited[p.id] ? icon("check").replace('class="i"', 'class="i done"') : undefined)
const pinRow = p => row(`data-pin="${p.id}"`, "pin", "#ff3d8b", esc(p.name), esc(p.note || tr("Your pin")))
// fold the search sheet down and fit the lettered pins in the map above it
function showHits() {
  if (!hits) return
  const wide = innerWidth >= 900
  if (!wide) sheet.classList.add("peek")
  zoomToItems(hits.map(id => place[id]), wide ? 110 : innerHeight * .4 + 110)
}
const missionRow = m => row(`data-mission="${m.id}"`, "mission", m.heist ? "#ff3d8b" : "#8e8e93", esc(missionName(m)) + (m.heist ? ` · ${tr("Heist")}` : ""), esc(`${chapterName(m)} · ${who(m)}`), st.done[m.id] ? icon("check").replace('class="i"', 'class="i done"') : undefined)
const doneOf = (n, l) => esc(tr("{n} of {t} {done}", { n, t: l.total, done: many(l.tick.done) }))
const layerRow = l => row(`data-set="${l.id}"`, `set:${l.id}`, l.color, esc(l.name), `${l.tick ? doneOf(seenIn(l), l) : tr("{n} in Leonida", { n: num(l.total) })}${st.on.includes(l.id) ? ` · ${tr("on the map")}` : ""}`)
const collRow = c => row(`data-coll="${c.id}"`, "collectible", "#ff9500", esc(c.name), tr("{n} of {t} found", { n: foundOf(c), t: c.total }))
function wire(root = body) {
  root.querySelectorAll("[data-place]").forEach(b => b.onclick = () => openPlace(b.dataset.place))
  root.querySelectorAll("[data-pin]").forEach(b => b.onclick = () => { const p = myPins().find(x => x.id === b.dataset.pin); push({ type: "pin", id: b.dataset.pin }); if (p) focus(p.x, p.y) })
  root.querySelectorAll("[data-mission]").forEach(b => b.onclick = () => push({ type: "mission", id: b.dataset.mission }))
  root.querySelectorAll("[data-set]").forEach(b => b.onclick = () => openSet(b.dataset.set))
  root.querySelectorAll("[data-coll]").forEach(b => b.onclick = () => openSet(b.dataset.coll))
  root.querySelectorAll("[data-region]").forEach(b => b.onclick = () => { push({ type: "region", id: b.dataset.region }); const r = region[b.dataset.region]; zoomToItems(pinned.filter(p => p.region === r.id)) })
  root.querySelectorAll("[data-list]").forEach(b => b.onclick = () => openList(b.dataset.list))
  root.querySelectorAll("[data-left]").forEach(b => b.onclick = openLeft)
  root.querySelectorAll("[data-hundred]").forEach(b => b.onclick = openHundred)
  root.querySelectorAll("[data-run]").forEach(b => b.onclick = () => push({ type: "run", id: "mine" }))
}
function openList(id) {
  push({ type: "list", id })
  if (cat[id] && pinned.some(p => p.cat === id)) { filter = id; drawChips(); zoomToItems(pinned.filter(p => p.cat === id)) }
}
let hitsT = 0
function drawSearch(v) {
  const q = norm(v.q)
  if (!q) {
    const counts = id => id === "mission" ? data.missions.length : id === "collectible" ? data.collectibles.length : data.places.filter(p => p.cat === id).length
    const rp = (st.recentP || []).map(id => place[id]).filter(Boolean), rq = st.recentQ || []
    const favs = Object.keys(st.fav || {}).map(id => place[id]).filter(Boolean), mine = myPins()
    const saved = favs.length || mine.length ? `<p class="sec">${tr("Saved")}</p><div class="group">${favs.map(p => placeRow(p)).join("")}${mine.map(pinRow).join("")}</div>` : ""
    body.innerHTML = saved + (rq.length || rp.length ? `<p class="sec chap">${tr("Recents")}<button class="acct-link" id="clearRecents">${tr("Clear")}</button></p>
      ${rq.length ? `<div class="recent-q">${rq.map(x => `<button class="chip" data-q="${esc(x)}">${icon("search")}${esc(x)}</button>`).join("")}</div>` : ""}
      ${rp.length ? `<div class="group">${rp.map(p => placeRow(p)).join("")}</div>` : ""}` : "") + oneGroup(leftRow() + hundredRow() + runRow()) + `<p class="sec">${tr("Browse")}</p><div class="grid">${data.categories.map(c => `<button class="tile" data-list="${c.id}"><span class="ic" style="--c:${c.color}">${icon(c.id)}</span>${esc(short(c.name))}<small style="color:var(--text2)">${counts(c.id)}</small></button>`).join("")}</div>
      ${[true, false].map(todo => `<p class="sec">${tr(todo ? "Things to do" : "Shops & services")}</p><div class="grid">${kinds(todo).map(l => `<button class="tile" data-set="${l.id}"><span class="ic" style="--c:${l.color}">${icon(`set:${l.id}`)}</span>${esc(short(l.name))}<small style="color:var(--text2)">${l.total}</small></button>`).join("")}</div>`).join("")}
      <p class="sec">${tr("Regions")}</p><div class="group">${data.regions.map(r => row(`data-region="${r.id}"`, "region", r.color, esc(r.name), `${tr("{n} places", { n: data.places.filter(p => p.region === r.id && p.cat !== "people").length })} · ${esc(r.inspiration)}`, undefined, true)).join("")}</div>
      <p class="fine">${esc(data.disclaimer)}</p>`
  } else {
    const res = search(data, v.q, { spoilers: st.spoilers })
    const mineHit = myPins().filter(p => norm(p.name + " " + p.note).includes(norm(v.q)))
    // the places first, so a town's own shops don't take all the letters
    hits = ["place", "spot"].flatMap(k => res.filter(r => r.kind === k && r.item.x != null)).slice(0, 26).map(r => r.item.id)
    if (!hits.length) hits = null
    // beside the map, the matches come into view once you stop typing
    clearTimeout(hitsT)
    if (hits && innerWidth >= 900 && v.shown !== q) hitsT = setTimeout(() => { if (top() === v && hits && norm(v.q) === q) { v.shown = q; zoomToItems(hits.map(id => place[id]), 0, fitS * 6) } }, 450)
    say(count(res.length + mineHit.length, "{n} result", "{n} results"))
    queue()
    if (!res.length && !mineHit.length) body.innerHTML = `<div class="empty"><b>${tr("No results")}</b>${tr("Nothing in Leonida matches “{q}”.", { q: esc(v.q) })}${st.spoilers ? "" : `<br>${tr("Mission names are hidden. Turn on spoilers in Settings to search them.")}`}</div>`
    else {
      const parts = { region: [], place: [], spot: [], todo: [], layer: [], mission: [], collectible: [] }, letter = p => hits && hits.includes(p.id) ? String.fromCharCode(65 + hits.indexOf(p.id)) : ""
      res.forEach(r => parts[r.kind === "spot" && isTodo(layer[r.item.set]) ? "todo" : r.kind].push(r.item))
      body.innerHTML = [
        mineHit.length && `<p class="sec">${tr("Your pins")}</p><div class="group">${mineHit.map(pinRow).join("")}</div>`,
        parts.layer.length && `<div class="group">${parts.layer.map(layerRow).join("")}</div>`,
        hits && `<button class="act wide showmap" id="showHits">${icon("map")}${tr("Show {n} on the map", { n: hits.length })}</button>`,
        parts.place.length && `<p class="sec">${tr("Places")}</p><div class="group">${parts.place.map(p => placeRow(p, letter(p))).join("")}</div>`,
        parts.todo.length && `<p class="sec">${tr("Things to do")}</p><div class="group">${parts.todo.map(p => placeRow(p, letter(p))).join("")}</div>`,
        parts.spot.length && `<p class="sec">${tr("Shops & services")}</p><div class="group">${parts.spot.map(p => placeRow(p, letter(p))).join("")}</div>`,
        parts.region.length && `<p class="sec">${tr("Regions")}</p><div class="group">${parts.region.map(r => row(`data-region="${r.id}"`, "region", r.color, esc(r.name), esc(r.inspiration), undefined, true)).join("")}</div>`,
        parts.mission.length && `<p class="sec">${tr("Missions")}</p><div class="group">${parts.mission.map(missionRow).join("")}</div>`,
        parts.collectible.length && `<p class="sec">${tr("Collectibles")}</p><div class="group">${parts.collectible.map(collRow).join("")}</div>`,
      ].filter(Boolean).join("")
      $("#showHits") && ($("#showHits").onclick = showHits)
    }
  }
  if (!q) {
    hits = null; queue()
    body.querySelectorAll("[data-q]").forEach(b => b.onclick = () => { v.q = b.dataset.q; $("#q").value = v.q; drawSearch(v) })
    $("#clearRecents") && ($("#clearRecents").onclick = () => { st.recentQ = []; st.recentP = []; save(false); drawSearch(v) })
  }
  wire()
}
function drawPlace(v) {
  const p = place[v.id], c = cat[p.cat]
  const here = data.places.filter(o => o.at === p.id)
  const ms = data.missions.filter(m => m.at === p.id)
  const parent = p.at && place[p.at], tick = c.tick || { todo: tr("Mark visited"), done: tr("Visited") }
  const tagText = tr({ confirmed: "Confirmed by Rockstar", spotted: "Seen in official footage", guide: "Found in the game by players", speculation: "Fan theory" }[p.tag])
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${c.color}">${icon(p.cat)}</span><div><h2>${esc(p.name)}</h2><p>${esc(where(p))}</p><span class="badge ${p.tag}">${tagText}</span></div></div>
    <p class="note">${esc(p.note)}</p>
    <div class="actions">
      ${c.plain ? "" : `<button class="act${st.visited[p.id] ? " on" : ""}" id="visit">${icon("check")}${st.visited[p.id] ? tick.done : tick.todo}</button>`}
      <button class="act${st.fav?.[p.id] ? " on" : ""}" id="fav" aria-pressed="${!!st.fav?.[p.id]}">${icon(st.fav?.[p.id] ? "star" : "unstar")}${tr(st.fav?.[p.id] ? "Saved" : "Save")}</button>
      <button class="act" id="share" aria-label="${tr("Share")}">${icon("share")}<span>${tr("Share")}</span></button>
    </div>
    ${p.x != null ? `<div class="group">${row('id="addRun"', "pin", "#ff3d8b", tr(inRun(p.id) ? "In your run" : "Add to your run"), st.run.length ? count(st.run.length, "{n} stop", "{n} stops") : tr("Line up stops, then share them"), icon(inRun(p.id) ? "check" : "plus").replace('class="i"', 'class="i chev"'))}</div>` : ""}
    ${p.code ? `<div class="group code"><div class="row"><span class="t"><b>${tr("Safe code")}</b></span><span class="val">${esc(p.code)}</span></div></div>` : ""}
    ${parent ? `<p class="sec">${tr("Found at")}</p><div class="group">${placeRow(parent)}</div>` : ""}
    ${here.length ? `<p class="sec">${tr("Here")}</p><div class="group">${here.map(p => placeRow(p)).join("")}</div>` : ""}
    ${ms.length ? `<p class="sec">${tr("Missions that start here")}</p><div class="group">${ms.map(missionRow).join("")}</div>` : ""}
    ${p.x != null ? nearbyHTML(p, 3, p.id) + todoHTML(p) + handyHTML(p) : ""}
    ${p.region ? `<p class="sec">${tr("Region")}</p><div class="group">${row(`data-region="${p.region}"`, "region", region[p.region].color, esc(region[p.region].name), esc(region[p.region].inspiration), undefined, true)}</div>` : ""}
    <p class="fine">${tr(p.x != null ? "Pin positions are approximate." : "It's in the game, but we don't have its exact spot yet.")} <a href="#report/${p.id}" id="report">${tr("Report a mistake")}</a></p>`
  $("#addRun") && ($("#addRun").onclick = () => { toggleStop(p.id); drawPlace(v) })
  $("#report").onclick = e => { e.preventDefault(); push({ type: "report", id: p.id }) }
  if (!c.plain) $("#visit").onclick = () => { toggleVisit(p.id); drawPlace(v) }
  $("#fav").onclick = () => { st.fav ||= {}; st.fav[p.id] ? delete st.fav[p.id] : st.fav[p.id] = Date.now(); save(); drawPlace(v) }
  $("#share").onclick = async () => {
    const url = `${location.origin}${location.pathname}#place/${p.id}`
    try { if (navigator.share) await navigator.share({ title: p.name, url }); else { await navigator.clipboard.writeText(url); $("#share").lastChild.textContent = tr("Link copied") } } catch {}
  }
  wire()
}
function drawRegion(v) {
  const r = region[v.id], items = data.places.filter(p => p.region === r.id && p.cat !== "people")
  const seen = items.filter(p => st.visited[p.id]).length
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${r.color}">${icon("region")}</span><div><h2>${esc(r.name)}</h2><p>${tr("Inspired by {x}", { x: esc(r.inspiration) })}</p></div></div>
    <p class="note">${esc(r.blurb)}</p>
    <div class="bar"><i style="width:${items.length ? seen / items.length * 100 : 0}%"></i></div><p class="fine">${tr("{n} of {t} visited", { n: seen, t: items.length })}</p>
    ${routeStops(r.id).length > 1 ? `<div class="actions"><button class="act wide" id="plan">${icon("route")}${tr("Plan a route")}</button></div>` : ""}
    <p class="sec">${tr("Places")}</p><div class="group">${items.sort((a, b) => prio(a) - prio(b) || a.name.localeCompare(b.name)).map(p => placeRow(p)).join("")}</div>`
  wire()
  const plan = $("#plan"); if (plan) plan.onclick = () => push({ type: "route", id: r.id })
}
// everything unfinished in one list: the next missions, the sets still short, then places by region
const leftover = () => ({ places: data.places.filter(p => p.cat !== "people" && !st.visited[p.id]), missions: data.missions.filter(m => !st.done[m.id]), sets: data.collectibles.filter(c => foundOf(c) < (c.need || c.total)) })
const leftText = () => { const { places, missions, sets } = leftover(); return [[places, "{n} place", "{n} places"], [missions, "{n} mission", "{n} missions"], [sets, "{n} set", "{n} sets"]].filter(([a]) => a.length).map(([a, one, many]) => count(a.length, one, many)).join(" · ") || tr("All done") }
const oneGroup = rows => rows.replaceAll('</div><div class="group">', "")   // rows that sit together share one card
const leftRow = () => `<div class="group"><button class="row" data-left><span class="ic" style="--c:var(--pink)">${icon("left")}</span><span class="t"><b>${tr("What's left")}</b><small>${leftText()}</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button></div>`
function openLeft() { push({ type: "left", id: "all" }) }
function drawLeft() {
  const { places, missions, sets } = leftover()
  const todo = kinds(true).filter(l => l.tick && seenIn(l) < l.total)
  const part = (name, n, rows) => n ? `<p class="sec chap">${esc(name)}<span>${tr("{n} left", { n })}</span></p><div class="group">${rows}</div>` : ""
  const inRegion = id => places.filter(p => (p.region || null) === id).sort((a, b) => prio(a) - prio(b) || a.name.localeCompare(b.name))
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:var(--pink)">${icon("left")}</span><div><h2>${tr("What's left")}</h2><p>${leftText()}</p></div></div>` +
    part(tr("Missions"), missions.length, missions.slice(0, 3).map(missionRow).join("") + (missions.length > 3 ? `<button class="row link" data-list="mission"><span class="t"><b>${tr("All missions")}</b></span></button>` : "")) +
    part(tr("Collectibles"), sets.length, sets.map(collRow).join("")) +
    (todo.length ? `<p class="sec chap">${tr("Things to do")}<span>${tr("{n} left", { n: num(todo.reduce((n, l) => n + l.total - seenIn(l), 0)) })}</span></p><div class="group">${todo.map(layerRow).join("")}</div>` : "") +
    data.regions.map(r => { const g = inRegion(r.id); return part(r.name, g.length, g.map(p => placeRow(p)).join("")) }).join("") +
    part(tr("Not placed yet"), inRegion(null).length, inRegion(null).map(p => placeRow(p)).join("")) +
    (places.length || missions.length || sets.length || todo.length ? "" : `<div class="empty"><b>${tr("Nothing left")}</b>${tr("You've finished everything on this map.")}</div>`)
  wire()
}
// what's near a spot that you haven't done yet, with how far it is as the crow flies
const distance = u => { const m = u * (data.metresPerUnit || 15); return m < 950 ? `${Math.max(10, Math.round(m / 10) * 10)} m` : `${(m / 1000).toFixed(1)} km` }
function nearbyHTML(at, n, skip = "") {
  const near = closest(at.set ? sets[at.set].filter(p => p.id !== skip && !st.visited[p.id]) : pinned.filter(p => p.id !== skip && !["people", "vehicle", "district"].includes(p.cat) && !st.visited[p.id] && !st.hidden.includes(p.cat)), at, n)
  return near.length ? `<p class="sec">${tr(at.set ? "Next nearest" : "Left to do nearby")}</p><div class="group" id="nearby">${near.map(({ p, d }) => placeRow(p, "", `${distance(d)} · ${KIND[p.kind] || cat[p.cat].one}`)).join("")}</div>` : ""
}
// the closest of each thing you need on the way, from any spot on the map
const HANDY = ["gas", "spray", "guns", "atm", "mod"]
function handyHTML(at) {
  const near = HANDY.filter(id => sets[id] && id !== at.set).map(id => ({ id, ...closest(sets[id].filter(p => p.id !== at.id), at, 1)[0] })).sort((a, b) => a.d - b.d)
  return near.length ? `<p class="sec">${tr("Handy nearby")}</p><div class="group" id="handy">${near.map(({ id, p, d }) => row(`data-place="${p.id}"`, `set:${id}`, layer[id].color, esc(p.name), `${distance(d)} · ${esc(layer[id].one)}`)).join("")}</div>` : ""
}
// and the closest thing you haven't done yet of each kind, four at most
function todoHTML(at) {
  const near = kinds(true).filter(l => l.tick && !l.spoiler && l.id !== at.set && sets[l.id]).map(l => ({ l, ...closest(sets[l.id].filter(p => p.id !== at.id && !st.visited[p.id]), at, 1)[0] })).filter(x => x.p).sort((a, b) => a.d - b.d).slice(0, 4)
  return near.length ? `<p class="sec">${tr("To do nearby")}</p><div class="group" id="todo">${near.map(({ l, p, d }) => row(`data-place="${p.id}"`, `set:${l.id}`, l.color, esc(p.name), `${distance(d)} · ${esc(l.one)}`)).join("")}</div>` : ""
}
// a run through what's left in a region: unvisited pins you can see, in the shortest order
const routeStops = id => pinned.filter(p => p.region === id && p.cat !== "people" && p.cat !== "vehicle" && !st.visited[p.id] && !st.hidden.includes(p.cat))
function drawRouteLine() {
  const line = $("#route")
  if (line) line.setAttribute("d", trip ? "M" + trip.ids.map(id => [place[id].x, place[id].y]).join("L") : "")
}
function drawRoute(v) {
  const r = region[v.id], stops = tour(routeStops(v.id))
  trip = { region: v.id, ids: stops.map(p => p.id) }
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${r.color}">${icon("route")}</span><div><h2>${tr("Route through {x}", { x: esc(r.short) })}</h2><p>${runSum(stops)}</p></div></div>
    <p class="note">${tr("The shortest order through every place you haven't visited, as the crow flies. Tick places off as you go and plan again.")}</p>
    <div class="actions"><button class="act" id="keepRoute">${icon("plus")}${tr("Make it your run")}</button><button class="act" id="shareRoute">${icon("share")}<span>${tr("Share")}</span></button></div>
    <div class="group">${stops.map((p, i) => placeRow(p, String(i + 1))).join("")}</div>`
  $("#keepRoute").onclick = () => keepRun(trip.ids)
  $("#shareRoute").onclick = e => shareRun(trip.ids, e.currentTarget)
  wire(); showStops(stops)
}
// the line and the numbers on the map, with the list folded down under them on a phone
function showStops(stops) {
  drawRouteLine()
  const wide = innerWidth >= 900
  if (!wide) sheet.classList.add("peek")
  if (stops.length) zoomToItems(stops, wide ? 110 : innerHeight * .4 + 110)
  queue()
}
// ---------- your run: stops you pick, in your order. A shared one is all in the link, and is saved only if it's kept. ----------
const inRun = id => st.run.includes(id)
const secretStop = p => !!layer[p.set]?.spoiler && !st.spoilers
const runRow = () => st.run.length ? `<div class="group">${row("data-run", "pin", "#ff3d8b", tr("Your run"), count(st.run.length, "{n} stop", "{n} stops"))}</div>` : ""
const runSum = stops => { const km = pathLength(stops) * (data.metresPerUnit || 15) / 1000; return tr("{n} stops · about {km} km", { n: stops.length, km: km < 10 ? km.toFixed(1) : Math.round(km) }) }
function toggleStop(id) {
  if (inRun(id)) st.run = st.run.filter(x => x !== id)
  else if (st.run.length >= MAX_STOPS) return say(tr("A run holds {n} stops.", { n: MAX_STOPS }))
  else st.run = [...st.run, id]
  save(false)
}
function keepRun(ids) { st.run = ids.slice(0, MAX_STOPS); save(false); stack.length = 0; push({ type: "run", id: "mine" }) }
async function shareLink(url, title, btn) {
  try { if (navigator.share) await navigator.share({ title, url }); else { await navigator.clipboard.writeText(url); btn.querySelector("span").textContent = tr("Link copied"); say(tr("Link copied")) } } catch {}
}
const shareRun = (ids, btn) => shareLink(`${location.origin}/app/#run/${encodeRun(ids)}`, tr("A run through Leonida"), btn)
function drawRun(v) {
  const own = v.id === "mine", run = own ? { ids: st.run.filter(id => place[id]?.x != null), lost: 0 } : decodeRun(v.id, Object.keys(place))
  const all = (run?.ids || []).map(id => place[id]).filter(p => p.x != null), stops = all.filter(p => !secretStop(p)), hidden = all.length - stops.length
  trip = { ids: stops.map(p => p.id) }
  if (filter) { filter = null; drawChips() }
  if (!own && !data.spots && (!run || run.lost)) body.innerHTML = `<div class="empty"><h2>${tr("Opening the run")}</h2></div>`   // its stops may be in a file that's still loading
  else if (!all.length) body.innerHTML = own ? `<div class="empty"><h2>${tr("Your run is empty")}</h2>${tr("Open any place and tap Add to your run.")}</div>` : `<div class="empty"><h2>${tr("This link doesn't work")}</h2>${tr("Part of it may be missing. Ask your friend to send it again.")}</div>`
  else {
    const ticks = stops.filter(p => !cat[p.cat].plain), done = ticks.filter(p => st.visited[p.id]).length
    body.innerHTML = `<div class="ph"><span class="ic" style="--c:var(--pink)">${icon("route")}</span><div><h2>${own ? tr("Your run") : v.minutes ? tr("About {n} minutes", { n: v.minutes }) : tr("A run from a friend")}</h2><p>${runSum(stops)}</p></div></div>
      ${ticks.length ? `<div class="bar"><i style="width:${done / ticks.length * 100}%"></i></div><p class="fine">${tr("{n} of {t} done", { n: done, t: ticks.length })}</p>` : ""}
      <div class="actions">${own ? `<button class="act on" id="runShare">${icon("share")}<span>${tr("Share")}</span></button>${stops.length > 2 ? `<button class="act" id="runSort">${tr("Shortest order")}</button>` : ""}<button class="act danger" id="runClear">${tr("Clear")}</button>`
        : `<button class="act on" id="runKeep">${icon("check")}${tr(st.run.length ? "Keep, and replace yours" : "Keep")}</button><button class="act" id="runNo">${tr("Not now")}</button>`}</div>
      <div class="group keep">${stops.map((p, i) => placeRow(p, String(i + 1))).join("")}</div>
      ${hidden ? `<p class="fine">${count(hidden, "{n} stop is a secret. Turn on spoilers in Settings to see it.", "{n} stops are secrets. Turn on spoilers in Settings to see them.")}</p>` : ""}
      ${run.lost ? `<p class="fine">${count(run.lost, "{n} stop isn't on this map.", "{n} stops aren't on this map.")}</p>` : ""}
      ${own ? `<p class="fine">${tr("The stops travel in the link and nowhere else.")}</p>` : ""}`
    if (own) {
      $("#runShare").onclick = e => shareRun(st.run, e.currentTarget)
      $("#runSort") && ($("#runSort").onclick = () => { const t = tour(all).map(p => p.id); st.run = [...t, ...st.run.filter(id => !t.includes(id))]; save(false); drawRun(v); say(tr("Shortest order")) })
      $("#runClear").onclick = () => { st.run = []; save(false); closeSheet() }
    } else {
      $("#runKeep").onclick = () => keepRun(run.ids)
      $("#runNo").onclick = closeSheet
    }
  }
  wire(); showStops(stops)
}
// ---------- your 100%: the game's own checklist, filled in from your ticks, and a plan for tonight ----------
const hpRows = () => data.hundred.flatMap(g => g.rows)
const fillSets = r => r.fill?.startsWith("items:") ? r.fill.slice(6).split(",") : []
const have = r => r.fill === "missions" ? data.missions.filter(m => st.done[m.id]).length
  : r.fill?.startsWith("cat:") ? data.places.filter(p => p.cat === r.fill.slice(4) && st.visited[p.id]).length
  : r.fill ? fillSets(r).reduce((s, id) => s + foundOf(coll[id]), 0) : st.found[`hp:${r.id}`] || 0
const hundredRow = () => `<div class="group"><button class="row" data-hundred><span class="ic" style="--c:var(--pink)">${icon("trophy")}</span><span class="t"><b>${tr("Your 100%")}</b><small>${tr("{p}% so far", { p: shown(total(data.hundred, have)) })}</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button></div>`
function openHundred() { push({ type: "hundred", id: "all" }) }
function openRow(r) {
  if (r.fill === "missions") return setTab("story")
  if (r.fill?.startsWith("cat:")) return openList(r.fill.slice(4))
  openSet(r.see ? r.see.split("/")[1] : fillSets(r)[0])
}
// where an evening starts: the middle of the map once you've zoomed in, or else your last tick
function startAt() {
  const { w, h } = size(), mid = { x: (w / 2 - view.x) / view.s, y: (h / 2 - view.y) / view.s }
  if (view.s / fitS > OVERVIEW) return mid
  const last = Object.entries(st.visited).sort((a, b) => b[1] - a[1]).map(([id]) => place[id]).find(p => p?.x != null)
  return last || place["jasons-house"]
}
function planRun(minutes) {
  const todo = hpRows().filter(r => r.fill && r.fill !== "missions" && have(r) < r.need).map(r => ({ left: r.need - have(r),
    items: (r.fill.startsWith("cat:") ? data.places.filter(p => p.cat === r.fill.slice(4)) : fillSets(r).flatMap(id => sets[id] || [])).filter(p => p.x != null && !st.visited[p.id]) }))
  const got = plan(todo, startAt(), minutes, data.metresPerUnit || 15)
  if (!got.stops.length) return say(tr("Nothing close enough for that. Try longer."))
  push({ type: "run", id: encodeRun(got.stops.map(p => p.id)), minutes: got.minutes })
}
function drawHundred(v) {
  const pct = () => shown(total(data.hundred, have)), need = r => r.of > r.need ? tr("{n} of {t} needed", { n: num(r.need), t: num(r.of) }) : r.of ? tr("All {n} needed", { n: num(r.need) }) : tr("{n} needed", { n: num(r.need) })
  const done = r => have(r) >= r.need, color = r => done(r) ? "#34c759" : "var(--pink)"
  const bar = r => `<span class="lbar"><i style="width:${Math.min(1, have(r) / r.need) * 100}%;background:${color(r)}"></i></span>`
  const line = r => r.fill ? `<button class="row layer-row" data-hp="${r.id}" style="--c:${color(r)}"><span class="t"><b>${esc(r.name)}</b><small>${bar(r)}${num(have(r))} / ${num(r.need)}</small></span>${icon(done(r) ? "check" : "chev").replace('class="i"', `class="i ${done(r) ? "done" : "chev"}"`)}</button>`
    : r.need === 1 ? `<button class="row${done(r) ? " on" : ""}" data-hptick="${r.id}" aria-pressed="${done(r)}"><span class="t"><b>${esc(r.name)}</b></span><span class="chk">${icon("check")}</span></button>`
    : `<div class="row hp"><label class="t" for="hp-${r.id}"><b>${esc(r.name)}</b><small>${need(r)}</small></label>${r.see ? `<button class="round" data-hp="${r.id}" aria-label="${esc(tr("{x}: show on the map", { x: r.name }))}">${icon("map")}</button>` : ""}<input id="hp-${r.id}" data-hpn="${r.id}" type="number" inputmode="numeric" min="0" max="${r.of || r.need}" placeholder="0" value="${have(r) || ""}"></div>`
  const quick = quickest(data.hundred, have), y = v.at
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:var(--pink)">${icon("trophy")}</span><div><h2>${tr("Your 100%")}</h2><p>${tr("The game's own checklist, filled in from your ticks")}</p></div></div>
    <div class="big"><p class="num"><span id="hpPct">${pct()}</span><small>%</small></p><div class="bar"><i id="hpBar" style="width:${total(data.hundred, have)}%"></i></div></div>
    <p class="sec">${tr("How long have you got?")}</p>
    <div class="actions">${[[30, tr("30 min")], [60, tr("1 hour")], [120, tr("2 hours")]].map(([m, t]) => `<button class="act" data-plan="${m}">${t}</button>`).join("")}</div>
    <p class="fine">${tr("Lines up the closest things that still count, from the middle of your map or your last tick.")}</p>
    ${quick.length ? `<p class="sec">${tr("Closest to done")}</p><div class="group bare-rows">${quick.map(({ r, left }) => `<button class="row" data-hpjump="${r.id}"><span class="t"><b>${esc(r.name)}</b><small>${tr("{n} to go", { n: num(left) })} · +${r.pct}%</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button>`).join("")}</div>` : ""}
    ${data.hundred.map(g => `<p class="sec chap">${esc(g.name)}<span>${g.rows.filter(done).length} / ${g.rows.length}</span></p><div class="group bare-rows">${g.rows.map(line).join("")}</div>`).join("")}
    <p class="fine">${tr("A guess: what each line is worth comes from GTA Boss, not Rockstar. In the game it's under Pause, Progress, Stats.")}</p>`
  const row = id => hpRows().find(r => r.id === id), again = () => { v.at = body.scrollTop; drawHundred(v) }
  body.querySelectorAll("[data-plan]").forEach(b => b.onclick = () => planRun(+b.dataset.plan))
  body.querySelectorAll("[data-hp]").forEach(b => b.onclick = () => openRow(row(b.dataset.hp)))
  body.querySelectorAll("[data-hptick]").forEach(b => b.onclick = () => { const k = `hp:${b.dataset.hptick}`; st.found[k] = st.found[k] ? 0 : 1; save(); again(); body.querySelector(`[data-hptick="${b.dataset.hptick}"]`).focus({ preventScroll: true }) })
  body.querySelectorAll("[data-hpn]").forEach(i => {
    i.oninput = () => { const r = row(i.dataset.hpn); st.found[`hp:${r.id}`] = Math.max(0, Math.min(r.of || r.need, Math.floor(+i.value) || 0)); save(); $("#hpPct").textContent = pct(); $("#hpBar").style.width = `${total(data.hundred, have)}%` }
    i.onchange = () => { i.value = have(row(i.dataset.hpn)) || "" }
  })
  body.querySelectorAll("[data-hpjump]").forEach(b => b.onclick = () => { const r = row(b.dataset.hpjump); if (r.fill) return openRow(r); const i = $(`#hp-${r.id}`); i.scrollIntoView({ block: "center" }); i.focus({ preventScroll: true }) })
  if (y) body.scrollTop = y
}
// ---------- a wrong pin: what's wrong, where it belongs, and an email the player sends themselves ----------
const WRONG = ["It's in the wrong place", "The name is wrong", "It isn't there", "Something else"]
const crossAt = () => { const { w, h } = size(), L = innerWidth >= 900 ? 410 : 0; return { x: (L + w) / 2, y: L ? h / 2 : (h - sheetH()) / 2 + 30 } }
function drawReport(v) {
  const p = place[v.id]; if (!p) return closeSheet()
  selected = p.id; v.what ??= p.x == null ? 3 : 0
  const moved = () => { const c = crossAt(), to = { x: (c.x - view.x) / view.s, y: (c.y - view.y) / view.s }; return { to, m: p.x == null ? 0 : Math.round(Math.hypot(to.x - p.x, to.y - p.y) * (data.metresPerUnit || 15)) } }
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${cat[p.cat].color}">${icon(p.cat)}</span><div><h2>${tr("What's wrong?")}</h2><p>${esc(p.name)}</p></div></div>
    <div class="group keep bare-rows" role="radiogroup" aria-label="${tr("What's wrong?")}">${WRONG.map((w, i) => `<button class="row" role="radio" aria-checked="${v.what === i}" data-what="${i}"><span class="t"><b>${[tr("It's in the wrong place"), tr("The name is wrong"), tr("It isn't there"), tr("Something else")][i]}</b></span>${v.what === i ? icon("check").replace('class="i"', 'class="i done"') : ""}</button>`).join("")}</div>
    ${v.what === 0 ? `<p class="fine">${tr("Move the map until the cross is on the right spot.")}</p>` : ""}
    <div class="pin-form"><textarea id="wrongNote" rows="2" maxlength="500" aria-label="${tr("Anything else (optional)")}" placeholder="${tr("Anything else (optional)")}">${esc(v.note || "")}</textarea></div>
    <div class="actions"><a class="act on wide" id="wrongMail" href="mailto:info@jaybulb.com">${tr("Write the email")}</a></div>
    <p class="fine">${tr("It opens in your mail app, filled in. You press send.")}</p>`
  $("#cross")?.remove()
  if (v.what === 0) {
    const c = document.createElement("div"), at = crossAt(); c.id = "cross"; c.setAttribute("aria-hidden", "true"); mapEl.appendChild(c); c.style.left = `${at.x}px`; c.style.top = `${at.y}px`
    if (!v.placed && p.x != null) { v.placed = true; const s = Math.max(view.s, fitS * 6); setView({ s, x: at.x - p.x * s, y: at.y - p.y * s }) }
  }
  body.querySelectorAll("[data-what]").forEach(b => b.onclick = () => { v.what = +b.dataset.what; drawReport(v); body.querySelector(`[data-what="${v.what}"]`).focus({ preventScroll: true }) })
  $("#wrongNote").oninput = e => v.note = e.target.value
  $("#wrongMail").onclick = e => { const { to, m } = moved(); e.currentTarget.href = reportMail(p, { what: WRONG[v.what], to: v.what === 0 && (p.x == null || m > 15) ? to : null, metres: m, version: VERSION, note: v.note }) }
  queue()
}
function drawMission(v) {
  const m = mission[v.id], at = m.at && place[m.at]
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${m.heist ? "#ff3d8b" : "#8e8e93"}">${icon("mission")}</span><div><h2>${esc(missionName(m))}</h2><p>${esc(chapterName(m))} · ${tr("Mission {n}", { n: m.n })}</p>${m.heist ? `<span class="badge heist">${tr("Heist")}</span>` : ""}</div></div>
    <p class="note">${tr("Played as {x}.", { x: esc(who(m)) })}${st.spoilers ? "" : ` ${tr("The name is hidden; turn on spoilers in Settings to see it.")}`}</p>
    <div class="actions"><button class="act wide${st.done[m.id] ? " on" : ""}" id="done">${icon("check")}${tr(st.done[m.id] ? "Done" : "Mark done")}</button></div>
    ${at ? `<p class="sec">${tr("Starts at")}</p><div class="group">${placeRow(at)}</div>` : ""}`
  $("#done").onclick = () => { st.done[m.id] ? delete st.done[m.id] : st.done[m.id] = Date.now(); save(); drawMission(v) }
  wire()
}
function drawCollectible(v) {
  const c = coll[v.id], n = foundOf(c), t = ticked(c), pins = sets[c.id]
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:#ff9500">${icon(c.id)}</span><div><h2>${esc(c.name)}</h2><p>${tr("Collectible · {n} in Leonida", { n: c.total })}</p></div></div>
    <p class="note">${esc(c.note)}</p>
    <div class="stepper"><button class="round" id="dec" aria-label="${tr("One fewer")}">${icon("minus")}</button><div class="num" aria-live="polite">${n}<small> / ${c.total}</small></div><button class="round" id="inc" aria-label="${tr("One more")}">${icon("plus")}</button></div>
    <div class="bar"><i style="width:${n / c.total * 100}%"></i></div>
    ${c.need ? `<p class="fine">${tr("{n} of {t} needed for a 100% save", { n: c.need, t: c.total })}. ${n >= c.need ? tr("You have enough.") : tr("{n} to go.", { n: c.need - n })}</p>` : ""}
    ${c.id === "ramp-jumps" && st.found["stunt-jumps"] ? `<p class="fine">${tr("You'd counted {n} stunts before they were split into four kinds.", { n: +st.found["stunt-jumps"] })}</p>` : ""}
    ${!c.pre ? `<p class="fine">${tr("We don't have their exact spots yet. Count them here as you find them.")}</p>`
      : `<p class="fine">${t && n > t ? `${tr("{n} ticked on the map; the rest you counted yourself.", { n: t })} ` : ""}${tr("Tick them off below or on the map.")} ${tr("Spots from {x}.", { x: GTAVIMAP })}</p>` +
        (pins ? data.regions.map(r => { const g = pins.filter(p => p.region === r.id); return g.length ? `<p class="sec chap">${esc(r.name)}<span>${g.filter(p => st.visited[p.id]).length} / ${g.length}</span></p><div class="group">${g.map(p => tickRow(p, cat[p.cat])).join("")}</div>` : "" }).join("")
          : `<p class="fine" role="status">${tr("Loading the pins…")}</p>`)}`
  const step = k => { const y = body.scrollTop; countBy(c, k); drawCollectible(v); body.scrollTop = y }
  $("#dec").onclick = () => step(-1); $("#inc").onclick = () => step(1)
  wire(); wireTicks(() => drawCollectible(v))
}
// one kind of shop or thing to do: what it's for, a switch to keep it on the map with everything else, and where they all are
function drawLayer(v) {
  const l = layer[v.id], c = cat[`set:${l.id}`], pins = sets[l.id], on = st.on.includes(l.id), seen = l.tick && pins ? pins.filter(p => st.visited[p.id]).length : 0
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${l.color}">${icon(c.id)}</span><div><h2>${esc(l.name)}</h2><p>${tr("{n} in Leonida", { n: num(l.total) })}</p></div></div>
    <p class="note">${esc(l.note)}</p>
    ${l.tick ? `<div class="bar"><i style="width:${seen / l.total * 100}%"></i></div><p class="fine">${doneOf(seen, l)}</p>` : ""}
    <div class="group keep">${onRow(l, tr("Keep on the map"), tr("Show these along with everything else"))}</div>
    ${pins ? data.regions.map(r => { const g = pins.filter(p => p.region === r.id).sort((a, b) => a.name.localeCompare(b.name, undefined, { numeric: true })); return g.length ? `<p class="sec chap">${esc(r.name)}<span>${l.tick ? `${g.filter(p => st.visited[p.id]).length} / ` : ""}${g.length}</span></p><div class="group">${g.map(p => l.tick ? tickRow(p, c) : placeRow(p, "", "")).join("")}</div>` : "" }).join("")
      : `<p class="fine" role="status">${tr("Loading the pins…")}</p>`}
    <p class="fine">${tr("Spots from {x}.", { x: GTAVIMAP })}</p>`
  wire(); wireTicks(() => drawLayer(v)); wireOn(() => drawLayer(v))
}
// a switch that puts a layer on the map or takes it off
const onRow = (l, title = l.name, sub = tr("{n} in Leonida", { n: num(l.total) })) => `<button class="row layer-row${st.on.includes(l.id) || title !== l.name ? "" : " off"}" data-on="${l.id}" role="switch" aria-checked="${st.on.includes(l.id)}" style="--c:${l.color}">${title === l.name ? `<span class="ic">${icon(`set:${l.id}`)}</span>` : ""}<span class="t"><b>${esc(title)}</b><small>${esc(sub)}</small></span><span class="toggle" aria-hidden="true"><input type="checkbox" tabindex="-1"${st.on.includes(l.id) ? " checked" : ""}><span></span></span></button>`
const wireOn = draw => body.querySelectorAll("[data-on]").forEach(b => b.onclick = e => {
  e.preventDefault(); const id = b.dataset.on, y = body.scrollTop
  st.on = st.on.includes(id) ? st.on.filter(x => x !== id) : [...st.on, id]
  save(false); draw(); body.scrollTop = y; body.querySelector(`[data-on="${id}"]`)?.focus({ preventScroll: true }); queue()
})
// a row with its own tick on the left that never leaves the list; the rest of it opens the card
const tickRow = (p, c) => `<div class="row shop${st.visited[p.id] ? " on" : ""}"><button class="hit" data-hit="${p.id}" aria-pressed="${!!st.visited[p.id]}" aria-label="${esc(p.name)}: ${c.tick.todo.toLowerCase()}"><span class="chk">${icon("check")}</span></button><button class="go" data-place="${p.id}"><span class="t"><b>${esc(p.name)}</b><small>${esc([KIND[p.kind], p.x == null && tr("spot not mapped yet")].filter(Boolean).join(" · "))}</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button></div>`
const wireTicks = draw => body.querySelectorAll("[data-hit]").forEach(b => b.onclick = () => { const y = body.scrollTop, id = b.dataset.hit; toggleVisit(id); draw(); body.scrollTop = y; body.querySelector(`[data-hit="${id}"]`)?.focus({ preventScroll: true }) })
function drawList(v) {
  const c = cat[v.id]
  let rows, n
  if (v.id === "mission") {
    n = data.missions.length
    const done = data.missions.filter(m => st.done[m.id]).length
    rows = `<div class="bar"><i style="width:${done / n * 100}%"></i></div><p class="fine">${tr("{n} of {t} done", { n: done, t: n })}${st.spoilers ? "" : ` · ${tr("names hidden")}`}</p>` +
      [1, 2, 3, 4, 5].map(ch => { const ms = data.missions.filter(m => m.chapter === ch); return `<p class="sec">${esc(chapterName(ms[0]))}</p><div class="group">${ms.map(missionRow).join("")}</div>` }).join("")
  } else if (v.id === "service" || v.id === "todo") {
    const ls = kinds(v.id === "todo"); n = ls.reduce((a, l) => a + l.total, 0)
    rows = data.layerGroups.filter(g => ls.some(l => l.group === g.id)).map(g => `<p class="sec">${esc(g.name)}</p><div class="group">${ls.filter(l => l.group === g.id).map(layerRow).join("")}</div>`).join("") +
      (v.id === "todo" && !st.spoilers ? `<p class="fine">${tr("Secrets and easter eggs are hidden. Turn on spoilers in Settings to see them.")}</p>` : "")
  } else if (v.id === "collectible") {
    n = data.collectibles.length
    rows = `<div class="group">${data.collectibles.map(collRow).join("")}</div>`
  } else if (c.tick) {
    const { items, seen, word } = tally(v.id); n = items.length
    rows = `<div class="bar"><i style="width:${seen / n * 100}%"></i></div><p class="fine" id="hitCount">${tr("{n} of {t} {done}", { n: seen, t: n, done: word })}</p>` +
      data.regions.map(r => { const g = items.filter(p => p.region === r.id).sort((a, b) => (a.x == null) - (b.x == null) || a.name.localeCompare(b.name)); return g.length ? `<p class="sec chap">${esc(r.name)}<span>${g.filter(p => st.visited[p.id]).length} / ${g.length}</span></p><div class="group">${g.map(p => tickRow(p, c)).join("")}</div>` : "" }).join("") +
      (data.tips?.[v.id] ? `<p class="sec">${tr("Tips")}</p><div class="group tips">${data.tips[v.id].map(t => `<p>${esc(t)}</p>`).join("")}</div>` : "")
  } else {
    const items = data.places.filter(p => p.cat === v.id).sort((a, b) => a.name.localeCompare(b.name)); n = items.length
    rows = data.regions.map(r => { const g = items.filter(p => p.region === r.id); return g.length ? `<p class="sec">${esc(r.name)}</p><div class="group">${g.map(p => placeRow(p)).join("")}</div>` : "" }).join("") +
      (items.some(p => !p.region) ? `<p class="sec">${tr("Not placed yet")}</p><div class="group">${items.filter(p => !p.region).map(p => placeRow(p)).join("")}</div>` : "")
  }
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:${c.color}">${icon(c.id)}</span><div><h2>${esc(c.name)}</h2><p>${tr("{n} in Leonida", { n: num(n) })}</p></div></div>${rows}`
  wire()
  wireTicks(() => drawList(v))
}

// your own pin: name, note, delete
function drawPin(v) {
  const pin = (st.pins || []).find(p => p.id === v.id)
  if (!pin) return closeSheet()
  const day = new Date(pin.at).toLocaleDateString(lang, { month: "short", day: "numeric" }), done = !!st.visited[pin.id]
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:var(--pink)">${icon(pin.from != null ? "mission" : "pin")}</span><div><h2>${esc(pin.name)}</h2><p>${esc(sentBy(pin) || tr("Your pin"))} · ${day}</p></div></div>
    <div class="pin-form"><input id="pinName" value="${esc(pin.name)}" maxlength="60" aria-label="${tr("Name")}" placeholder="${tr("Name")}"><textarea id="pinNote" rows="3" maxlength="500" aria-label="${tr("Note")}" placeholder="${tr("A note: what's here, what to come back for")}">${esc(pin.note)}</textarea></div>
    <div class="actions">${pin.from != null ? `<button class="act${done ? " on" : ""}" id="pinDone" aria-pressed="${done}">${icon("check")}${tr(done ? "Mission passed" : "Mark done")}</button>` : `<button class="act" id="pinSend">${icon("mission")}${tr("Send as a mission")}</button>`}<button class="act danger" id="pinDel">${icon("close")}${tr("Delete")}</button></div>
    ${nearbyHTML(pin, 5)}${todoHTML(pin)}${handyHTML(pin)}
    <p class="fine">${tr("Only you see your pins.")} ${tr(acct.user ? "They sync with your account." : "Sign in to keep them on every device.")}</p>`
  const name = $("#pinName"), note = $("#pinNote")
  if (v.fresh) { v.fresh = false; setTimeout(() => { name.focus(); name.select() }, 350) }
  const upd = () => { const pin = (st.pins || []).find(p => p.id === v.id); if (!pin) return; pin.name = name.value.trim() || tr("My pin"); pin.note = note.value; save(); body.querySelector("h2").textContent = pin.name; const b = pinEls.get(pin.id); if (b) b.setAttribute("aria-label", pin.name); labelEls.get(pin.id)?.remove(); labelEls.delete(pin.id); queue() }
  name.oninput = upd; note.oninput = upd
  wire()
  $("#pinDel").onclick = () => { st.pins = st.pins.filter(p => p.id !== pin.id); delete st.visited[pin.id]; save(); forget(pin.id); closeSheet() }
  $("#pinSend") && ($("#pinSend").onclick = () => push({ type: "send", id: pin.id }))
  $("#pinDone") && ($("#pinDone").onclick = () => { toggleVisit(pin.id); if (st.visited[pin.id]) { say(tr("Mission passed")); navigator.vibrate?.(10) } drawPin(v) })
}
// ---------- missions: a pin of yours, sent to a friend. Everything is in the link; nothing is kept on a server. ----------
const sentBy = p => p.from == null ? "" : p.from ? tr("Mission from {x}", { x: p.from }) : tr("Mission from a friend")
// what the friend will see, and what they do see
const missionCard = p => `<div class="mcard"><span class="badge">${tr("New mission")}</span><h2>${esc(p.name || tr("Meet me here"))}</h2><p class="by">${esc(sentBy({ from: p.from || "" }))}</p>${p.note ? `<p class="say">${esc(p.note)}</p>` : ""}</div>`
const missionSpot = p => { const c = closest(pinned.filter(x => x.cat !== "people" && x.cat !== "vehicle"), p, 1)[0]; return c ? `<p class="sec">${tr("Near")}</p><div class="group">${placeRow(c.p, "", distance(c.d))}</div>` : "" }
function drawSend(v) {
  const pin = (st.pins || []).find(p => p.id === v.id)
  if (!pin) return closeSheet()
  const draft = () => ({ ...pin, name: pin.name === tr("My pin") ? "" : pin.name, from: st.me })
  body.innerHTML = `<div id="preview">${missionCard(draft())}</div>
    <div class="pin-form"><input id="sendMe" value="${esc(st.me)}" maxlength="30" autocomplete="given-name" aria-label="${tr("Your first name")}" placeholder="${tr("Your first name (optional)")}"></div>
    <div class="actions"><button class="act on" id="sendGo">${icon("share")}<span>${tr("Send")}</span></button></div>
    <p class="fine">${tr("Your friend's map opens on this card. The pin, the note and your name travel in the link and nowhere else.")}</p>`
  $("#sendMe").oninput = e => { st.me = e.target.value.trim(); save(false); $("#preview").innerHTML = missionCard(draft()) }
  $("#sendGo").onclick = e => shareLink(`${location.origin}/app/#go/${encodeMission(draft())}`, tr("New mission"), e.currentTarget)
}
function drawGo(v) {
  const m = decodeMission(v.id, data.size)
  if (!m) { body.innerHTML = `<div class="empty"><h2>${tr("This link doesn't work")}</h2>${tr("Part of it may be missing. Ask your friend to send it again.")}</div>`; return }
  guest = { ...m, id: "guest", name: m.name || tr("Meet me here") }; selected = "guest"
  body.innerHTML = `${missionCard(m)}<div class="actions"><button class="act on" id="goYes">${icon("check")}${tr("Accept")}</button><button class="act" id="goNo">${tr("Not now")}</button></div>${missionSpot(m)}
    <p class="fine">${tr("Accept keeps it with your own pins. Tick it off when you've done it.")}</p>`
  wire()
  $("#goNo").onclick = closeSheet
  $("#goYes").onclick = () => {
    const pin = { id: `u${Date.now().toString(36)}`, name: guest.name, note: m.note, x: m.x, y: m.y, at: Date.now(), from: m.from }
    st.pins = [...(st.pins || []), pin]; save(); navigator.vibrate?.(10)
    stack.length = 0; push({ type: "pin", id: pin.id })
  }
}
// a mission you've already taken opens as your pin, not as a new one
function openMission(text) {
  const m = decodeMission(text, data.size), same = m && (st.pins || []).find(p => p.from === m.from && Math.abs(p.x - m.x) < .06 && Math.abs(p.y - m.y) < .06)
  stack.length = 0; push(same ? { type: "pin", id: same.id } : { type: "go", id: text })
  if (m) focus(m.x, m.y)
}

// the layers panel: every category on the map, its count and how many you've visited, one switch each
const LAYER_CATS = () => mapCats.filter(c => c.id !== "people" && c.id !== "vehicle")
function drawLayers(v) {
  const cats = LAYER_CATS(), shown = cats.filter(c => !st.hidden.includes(c.id)).length, on = onKinds().length
  body.innerHTML = `<div class="ph"><span class="ic" style="--c:var(--pink)">${icon("layers")}</span><div><h2>${tr("Layers")}</h2><p>${tr(on ? on > 1 ? "{n} of {t} categories and {m} extras on the map" : "{n} of {t} categories and {m} extra on the map" : "{n} of {t} categories on the map", { n: shown, t: cats.length, m: on })}</p></div></div>
    <div class="lay-all"><button class="act" id="showAll">${tr("Show all")}</button><button class="act" id="hideAll">${tr("Hide all")}</button></div>
    <p class="sec">${tr("Categories")}</p>
    <div class="group">${cats.map(c => {
      const { items, seen, word } = tally(c.id), on = !st.hidden.includes(c.id)
      return `<button class="row layer-row${on ? "" : " off"}" data-layer="${c.id}" role="switch" aria-checked="${on}" style="--c:${c.color}"><span class="ic">${icon(c.id)}</span><span class="t"><b>${esc(c.name)}</b><small><span class="lbar"><i style="width:${items.length ? seen / items.length * 100 : 0}%"></i></span>${seen} / ${items.length} ${word}</small></span><span class="toggle" aria-hidden="true"><input type="checkbox" tabindex="-1"${on ? " checked" : ""}><span></span></span></button>`
    }).join("")}</div>
    ${data.layerGroups.map(g => `<p class="sec">${esc(g.name)}</p><div class="group">${kinds(!!g.todo).filter(l => l.group === g.id).map(l => onRow(l)).join("")}</div>`).join("")}
    <p class="fine">${tr("Shops and things to do show once you zoom in. Characters and vehicles show from their chips.")}</p>`
  wireOn(() => drawLayers(v))
  body.querySelectorAll("[data-layer]").forEach(b => b.onclick = e => { e.preventDefault(); const id = b.dataset.layer; st.hidden = st.hidden.includes(id) ? st.hidden.filter(x => x !== id) : [...st.hidden, id]; save(); drawLayers(v); queue() })
  $("#showAll").onclick = () => { st.hidden = []; save(); drawLayers(v); queue() }
  $("#hideAll").onclick = () => { st.on = []; st.hidden = LAYER_CATS().map(c => c.id); save(); drawLayers(v); queue() }
}
$("#layers").onclick = () => { stack.length = 0; filter = null; drawChips(); push({ type: "layers", id: "all" }) }

// drag the sheet down to close it
{
  let y0 = null, dy = 0
  const down = e => { if (e.target.closest("button, input")) return; y0 = e.clientY; dy = 0; sheet.classList.add("dragging"); e.currentTarget.setPointerCapture(e.pointerId) }
  const move = e => { if (y0 == null) return; dy = Math.max(0, e.clientY - y0); sheet.style.transform = `translateY(${dy}px)` }
  const up = () => { if (y0 == null) return; y0 = null; sheet.classList.remove("dragging"); sheet.style.transform = ""; if (dy > 90) closeSheet() }
  for (const h of [$("#grab"), head]) { h.addEventListener("pointerdown", down); h.addEventListener("pointermove", move); h.addEventListener("pointerup", up); h.addEventListener("pointercancel", up) }
}

// ---------- settings ----------
function toggleRow(key, title, sub) {
  return `<label class="row"><span class="t"><b>${title}</b>${sub ? `<small>${sub}</small>` : ""}</span><span class="toggle"><input type="checkbox" data-key="${key}"${st[key] ? " checked" : ""}><span></span></span></label>`
}
function drawSettings() {
  const spots = data.places.filter(p => p.cat !== "people"), pv = spots.filter(p => st.visited[p.id]).length, md = Object.keys(st.done).filter(id => mission[id]).length
  const ct = data.collectibles.reduce((a, c) => a + c.total, 0), cf = data.collectibles.reduce((a, c) => a + foundOf(c), 0)
  const stat = (n, of, label) => `<div class="stat"><b>${n}<small> / ${of}</small></b><span>${label}</span><div class="bar"><i style="width:${n / of * 100}%"></i></div></div>`
  $("#settingsBody").innerHTML = `<h1>${tr("Settings")}</h1>
    <p class="sec">${tr("Account")}</p>
    <div class="group" id="acct">${acctHTML()}</div>
    <p class="sec">${tr("Progress")}</p>
    <div class="stats">${stat(pv, spots.length, tr("Places visited"))}${stat(md, data.missions.length, tr("Missions done"))}${stat(cf, ct, tr("Collectibles"))}</div>
    <p class="sec">${tr("Appearance")}</p>
    <div class="group"><div class="seg" role="group" aria-label="${tr("Appearance")}">${["system", "light", "dark"].map(t => `<button data-theme="${t}" aria-pressed="${st.theme === t}">${tr(t[0].toUpperCase() + t.slice(1))}</button>`).join("")}</div></div>
    <p class="sec">${tr("Language")}</p>
    <div class="group"><div class="seg" role="group" aria-label="${tr("Language")}">${LANGS.map(([id, name]) => `<button data-lang="${id}" aria-pressed="${(st.lang || "") === id}"${id ? ` lang="${id}"` : ""}>${id ? name : tr(name)}</button>`).join("")}</div></div>
    <p class="sec">${tr("Map")}</p>
    <div class="group">${toggleRow("labels", tr("Place names"), tr("Show names next to pins when zoomed in"))}${toggleRow("regions", tr("Region colours"), tr("Tint each of the six regions in its own colour"))}${toggleRow("contrast", tr("Black and white pins"), tr("Told apart by shape, not colour. Finished ones turn white."))}${toggleRow("cluster", tr("Group nearby pins"), tr("Merge pins that overlap into a count"))}${toggleRow("hideVisited", tr("Hide visited places"))}</div>
    <p class="foot keys">${tr("On a keyboard: / to search, arrows to move the map, + and − to zoom, Tab to go from pin to pin, Esc to close.")}</p>
    <p class="sec">${tr("Show on the map")}</p>
    <div class="group">${mapCats.filter(c => c.id !== "people" && c.id !== "vehicle").map(c => `<label class="row"><span class="ic" style="--c:${c.color}">${icon(c.id)}</span><span class="t"><b>${esc(c.name)}</b></span><span class="toggle"><input type="checkbox" data-cat="${c.id}"${st.hidden.includes(c.id) ? "" : " checked"}><span></span></span></label>`).join("")}</div>
    <p class="foot">${tr("Characters and vehicles show from their chips, or on the place they belong to.")}</p>
    <p class="sec">${tr("Spoilers")}</p>
    <div class="group">${toggleRow("spoilers", tr("Show mission names and secrets"), tr("Off until you've played them"))}</div>
    <p class="sec">${tr("Data")}</p>
    <div class="group"><button class="row link" id="export"><span class="t"><b>${tr("Export progress")}</b></span></button><button class="row danger" id="reset"><span class="t"><b>${tr("Reset progress")}</b></span></button></div>
    <p class="foot">${tr(acct.user ? "Progress syncs to your account at api.jaybulb.com. Nothing else is collected." : "Progress stays on this device unless you sign in. Nothing else is collected.")}</p>
    <p class="sec">${tr("About")}</p>
    <div class="group">
      <div class="row"><span class="t"><b>${tr("Version")}</b></span><span class="val">${VERSION}</span></div>
      <div class="row"><span class="t"><b>${tr("Map data")}</b></span><span class="val">${new Date(data.updated + "T12:00").toLocaleDateString(lang, { month: "short", day: "numeric", year: "numeric" })}</span></div>
      <a class="row link" href="https://github.com/nulljosh/flamingo"><span class="t"><b>${tr("Source code")}</b></span></a>
      <a class="row link" href="/brand/"><span class="t"><b>${tr("Brand kit")}</b></span></a>
      <a class="row link" href="mailto:info@jaybulb.com?subject=Flamingo%20map"><span class="t"><b>${tr("Report a wrong pin")}</b></span></a>
    </div>
    <p class="foot">${esc(data.disclaimer)} ${tr("Grand Theft Auto is a trademark of Take-Two Interactive.")} ${tr("Place names come from the game, its trailers and Rockstar's site, checked against community maps.")} ${tr("Coastline and many pin positions: {x} map tiles and landmarks ({y}), traced and simplified.", { x: `<a href="https://map.gtadb.org" target="_blank" rel="noopener">GTADB</a>`, y: `<a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noopener">CC BY 4.0</a>` })} ${tr("Collectible, shop and activity positions: {x}.", { x: GTAVIMAP })}</p>`
  const b = $("#settingsBody")
  wireAcct(b)
  b.querySelectorAll("[data-theme]").forEach(x => x.onclick = () => { st.theme = x.dataset.theme; save(false); applyTheme(); drawSettings() })
  b.querySelectorAll("[data-lang]").forEach(x => x.onclick = () => { if ((st.lang || "") === x.dataset.lang) return; st.lang = x.dataset.lang; save(false); location.reload() })
  b.querySelectorAll("[data-key]").forEach(x => x.onchange = () => { st[x.dataset.key] = x.checked; save(false); applySettings() })
  b.querySelectorAll("[data-cat]").forEach(x => x.onchange = () => { st.hidden = x.checked ? st.hidden.filter(c => c !== x.dataset.cat) : [...st.hidden, x.dataset.cat]; save(); queue() })
  $("#export").onclick = () => {
    const blob = new Blob([JSON.stringify({ app: "flamingo", exported: new Date().toISOString(), visited: st.visited, done: st.done, found: st.found, savePct: st.savePct, saved: st.fav || {}, pins: st.pins || [] }, null, 2)], { type: "application/json" })
    const a = document.createElement("a"); a.href = URL.createObjectURL(blob); a.download = "flamingo-progress.json"; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1000)
  }
  const reset = $("#reset")
  reset.onclick = () => {
    if (!reset.dataset.armed) { reset.dataset.armed = 1; reset.querySelector("b").textContent = tr("Tap again to reset everything"); setTimeout(() => { if (reset.isConnected) { delete reset.dataset.armed; reset.querySelector("b").textContent = tr("Reset progress") } }, 3000); return }
    st.visited = {}; st.done = {}; st.found = {}; save(); drawSettings(); queue()
  }
}
const moreContrast = matchMedia("(prefers-contrast: more)"); moreContrast.onchange = () => applySettings()
function applySettings() { mapEl.classList.toggle("tints", !!st.regions); mapEl.classList.toggle("mono", st.contrast || moreContrast.matches); queue() }

// ---------- story: the mission checklist, and a guess from the save's completion % ----------
function drawStory() {
  const ms = data.missions, n = ms.filter(m => st.done[m.id]).length
  const next = ms.find(m => !st.done[m.id])
  const where = m => tr("{chapter}, mission {n}", { chapter: chapterName(m), n: m.n }) + (st.spoilers && m.name ? `: ${m.name}` : "")
  const guessHTML = () => {
    const g = st.savePct !== "" ? estimate(st.savePct, ms) : null
    return g ? (g.finished ? tr("That's past the end of the story: all {n} missions are probably done.", { n: ms.length }) : tr("About {n} of {t} missions done. You're probably on {x}.", { n: g.done, t: ms.length, x: `<b>${esc(where(g.next))}</b>` })) + `<button class="act" id="applyGuess">${icon("check")}${tr("Mark the first {n} done", { n: g.done })}</button>` : tr("Enter the % from your save's pause menu and Flamingo guesses where you are.")
  }
  $("#storyBody").innerHTML = `<h1>${tr("Story")}</h1>
    <div class="big"><p class="num">${n}<small> / ${ms.length} ${tr("missions")}</small></p><div class="bar"><i style="width:${n / ms.length * 100}%"></i></div>
      <p class="next">${next ? `${tr("Next up:")} <b>${esc(where(next))}</b>` : `<b>${tr("Story complete.")}</b>`}</p></div>
    ${oneGroup(hundredRow() + leftRow())}
    <p class="sec">${tr("Where am I?")}</p>
    <div class="group">
      <div class="guess"><label for="pct">${tr("Completion on your save")}</label><span class="pct"><input id="pct" type="number" inputmode="decimal" min="0" max="100" step="0.1" placeholder="0" value="${esc(st.savePct)}">%</span></div>
      <div class="guess-out" id="guessOut">${guessHTML()}</div>
    </div>
    <p class="foot">${tr("A guess. It assumes the story is {n}% of a 100% save, as GTA Boss found. Rockstar hasn't published the real weights.", { n: STORY_SHARE })}</p>
    ${[1, 2, 3, 4, 5].map(ch => { const cm = ms.filter(m => m.chapter === ch), d = cm.filter(m => st.done[m.id]).length
      return `<p class="sec chap">${esc(chapterName(cm[0]))}<span>${d} / ${cm.length}</span></p><div class="group">${cm.map(m => `<button class="row${st.done[m.id] ? " on" : ""}${next && m.id === next.id ? " nextup" : ""}" data-done="${m.id}" aria-pressed="${!!st.done[m.id]}"><span class="chk">${icon("check")}</span><span class="t"><b>${esc(missionName(m))}</b><small>${esc(who(m))}</small></span>${m.heist ? `<span class="heist">${tr("Heist")}</span>` : ""}</button>`).join("")}</div>` }).join("")}
    <p class="sec">${tr("Places")}</p>
    <div class="group">${LAYER_CATS().map(c => { const { items, seen, word } = tally(c.id)
      return `<button class="row layer-row" data-list="${c.id}" style="--c:${c.color}"><span class="ic">${icon(c.id)}</span><span class="t"><b>${esc(c.name)}</b><small><span class="lbar"><i style="width:${items.length ? seen / items.length * 100 : 0}%"></i></span>${seen} / ${items.length} ${word}</small></span>${icon("chev").replace('class="i"', 'class="i chev"')}</button>` }).join("")}</div>
    <p class="sec">${tr("Collectibles")}</p>
    <div class="group">${data.collectibles.map(c => `<div class="row"><span class="ic" style="--c:#ff9500">${icon(c.id)}</span><span class="t"><b>${esc(c.name)}</b><small>${tr("{n} in Leonida", { n: c.total })}</small></span><span class="mini"><button data-step="${c.id}" data-k="-1" aria-label="${esc(tr("One fewer {x}", { x: c.name }))}">${icon("minus")}</button><output>${foundOf(c)}/${c.total}</output><button data-step="${c.id}" data-k="1" aria-label="${esc(tr("One more {x}", { x: c.name }))}">${icon("plus")}</button></span></div>`).join("")}</div>
    <p class="foot">${tr("Mission names follow the spoiler switch in Settings.")}</p>`
  const b = $("#storyBody")
  const pct = $("#pct")
  pct.oninput = () => { st.savePct = pct.value; save(); $("#guessOut").innerHTML = guessHTML(); wireGuess() }
  const wireGuess = () => $("#applyGuess") && ($("#applyGuess").onclick = () => { const k = missionsDone(st.savePct, ms.length); ms.forEach((m, i) => { if (i < k) st.done[m.id] ||= Date.now(); else delete st.done[m.id] }); save(); drawStory() })
  wireGuess()
  b.querySelectorAll("[data-done]").forEach(r => r.onclick = () => { const id = r.dataset.done; st.done[id] ? delete st.done[id] : st.done[id] = Date.now(); save(); const y = $("#story").scrollTop; drawStory(); $("#story").scrollTop = y })
  b.querySelectorAll("[data-list]").forEach(x => x.onclick = () => { setTab("map"); stack.length = 0; openList(x.dataset.list) })
  b.querySelector("[data-hundred]").onclick = () => { setTab("map"); stack.length = 0; openHundred() }
  b.querySelector("[data-left]").onclick = () => { setTab("map"); stack.length = 0; openLeft() }
  b.querySelectorAll("[data-step]").forEach(x => x.onclick = () => { const c = coll[x.dataset.step]; countBy(c, +x.dataset.k); x.parentElement.querySelector("output").textContent = `${st.found[c.id]}/${c.total}` })
}

// ---------- tabs ----------
const TABS = ["map", "story", "settings"]
function setTab(t) {
  const page = t !== "map"
  document.body.classList.toggle("on-page", page)
  document.body.classList.toggle("on-story", t === "story"); document.body.classList.toggle("on-settings", t === "settings")
  $("#tabMap").setAttribute("aria-selected", t === "map"); $("#tabStory").setAttribute("aria-selected", t === "story"); $("#tabSettings").setAttribute("aria-selected", t === "settings")
  $("#tabPill").style.transform = `translateX(${TABS.indexOf(t) * 88}px)`
  if (t === "settings") drawSettings()
  if (t === "story") drawStory()
  if (page) { sheet.classList.remove("open"); document.body.classList.remove("sheet-open"); history.replaceState(null, "", location.pathname + location.search + "#" + t) }
  else { if (stack.length) showSheet(); if (location.hash === "#settings" || location.hash === "#story") history.replaceState(null, "", location.pathname + location.search) }
}
$("#tabMap").onclick = () => setTab("map")
$("#tabStory").onclick = () => setTab("story")
$("#tabSettings").onclick = () => setTab("settings")
$("#searchBtn").onclick = () => openSearch()

// ---------- start ----------
drawWorld(); drawChips(); applySettings()
drawStreets(); loadSets("items"); loadSets("spots")
// first run: three hints in one card, once
if (!st.hinted && !/^#(go|run)\//.test(location.hash)) {   // a mission or a run from a friend speaks for itself
  const h = document.createElement("div"); h.className = "hint glass"; h.setAttribute("role", "dialog"); h.setAttribute("aria-label", tr("Getting started"))
  h.innerHTML = `<b>${tr("Welcome to Leonida")}</b>
    <p>${icon("map")}<span>${tr("Tap a region to zoom in. Tap a pin for its card.")}</span></p>
    <p>${icon("search")}<span>${tr("Search finds any place, mission or collectible.")}</span></p>
    <p>${icon("story")}<span>${tr("Story tracks your run. Type your save % to jump in.")}</span></p>
    <button class="act on" id="hintOk">${tr("Got it")}</button>`
  document.body.appendChild(h)
  $("#hintOk").onclick = () => { st.hinted = true; save(false); h.classList.add("gone"); setTimeout(() => h.remove(), 300) }
}
function onResize() { const f = fitView(); const first = fitS === 1; fitS = f.s; if (first) Object.assign(view, f); else clamp(view); render() }
addEventListener("resize", onResize); onResize()
setTimeout(() => pinEls.forEach(b => b.classList.remove("drop")), 900)
// deep links: #place/<id>, #region/<id>, #mission/<id>, #list/<id>, #search, #settings
function route() {
  const [kind, raw] = location.hash.slice(1).split("/")
  let id = ""; try { id = decodeURIComponent(raw || "") } catch {}   // a broken link opens the plain map
  if (kind === "settings" || kind === "story") return setTab(kind)
  if (document.body.classList.contains("on-page")) setTab("map")
  if (kind === "go") return openMission(location.hash.slice(4))
  if (kind === "hundred") { stack.length = 0; return openHundred() }
  if (kind === "run") { stack.length = 0; return push({ type: "run", id: raw || "mine" }) }
  if (kind === "report" && place[id]) { stack.length = 0; return push({ type: "report", id }) }
  if (kind === "place" && place[id]) openPlace(id, { fromMap: true })
  else if (kind === "region" && region[id]) { stack.length = 0; push({ type: "region", id }); zoomToItems(pinned.filter(p => p.region === id)) }
  else if (kind === "mission" && mission[id]) { stack.length = 0; push({ type: "mission", id }) }
  else if (kind === "collectible" && coll[id]) { stack.length = 0; openSet(id) }
  else if (kind === "layer" && layer[id]) { stack.length = 0; openSet(id) }
  else if (kind === "list" && cat[id]) { stack.length = 0; openList(id) }
  else if (kind === "left") { stack.length = 0; openLeft() }
  else if (kind === "search") { stack.length = 0; push({ type: "search", q: id }) }
  else if (kind === "layers") { stack.length = 0; push({ type: "layers", id: "all" }) }
}
route(); addEventListener("hashchange", route)
if ("serviceWorker" in navigator && location.protocol === "https:") navigator.serviceWorker.register("/sw.js").catch(() => {})
window.flamingo = { view, setView, openPlace, openSearch, setTab, render, data } // for the QA script
