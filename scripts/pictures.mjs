// Draws docs/architecture.svg and docs/timeline.svg for the README, with the numbers from the map data: node scripts/pictures.mjs
// Run it after build-data.mjs and on every release (add the version to RELEASES). Solid background, so they read in GitHub's dark mode too.
import { readFileSync, writeFileSync } from "node:fs"
const read = f => JSON.parse(readFileSync(new URL(`../web/data/${f}.json`, import.meta.url)))
const d = read("leonida"), count = f => read(f).sets.reduce((n, s) => n + s.items.length, 0)
const n = x => x.toLocaleString("en-US")
const VERSION = readFileSync(new URL("../web/app/app.js", import.meta.url), "utf8").match(/VERSION = "([\d.]+)"/)[1]

const W = 420, M = 20, C = { bg: "#0d1b26", card: "#172a38", ink: "#ffffff", soft: "#a9bccb", line: "#3b566a", pink: "#ff3d8b", sun: "#ff8a3d", sea: "#14b8c4" }
const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;")
const text = (x, y, s, { size = 14, weight = 400, fill = C.soft, anchor = "start" } = {}) => `<text x="${x}" y="${y}" font-size="${size}" font-weight="${weight}" fill="${fill}" text-anchor="${anchor}">${esc(s)}</text>`
const page = (h, label, title, sub, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${h}" viewBox="0 0 ${W} ${h}" role="img" aria-label="${esc(label)}" font-family="-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif">
<defs><linearGradient id="s" x1="0" x2="1"><stop stop-color="${C.sun}"/><stop offset="1" stop-color="${C.pink}"/></linearGradient></defs>
<rect width="${W}" height="${h}" rx="20" fill="${C.bg}"/>
${text(M, 46, title, { size: 24, weight: 700, fill: C.ink })}
${text(M, 70, sub)}
${body.join("\n")}
</svg>
`
// a card with a title and up to a few short lines
const card = (x, y, w, title, lines, { color = C.sea, solid = false } = {}) => `<rect x="${x}" y="${y}" width="${w}" height="${40 + lines.length * 20}" rx="14" fill="${solid ? "url(#s)" : C.card}"/>` +
  (solid ? "" : `<circle cx="${x + 18}" cy="${y + 22}" r="5" fill="${color}"/>`) +
  text(x + (solid ? 16 : 32), y + 27, title, { size: 16, weight: 600, fill: solid ? C.bg : C.ink }) +
  lines.map((l, i) => text(x + 16, y + 48 + i * 20, l, { fill: solid ? C.bg : C.soft })).join("")
const down = (x, y0, y1) => `<path d="M${x} ${y0}V${y1 - 2}M${x - 5} ${y1 - 8}l5 6l5-6" fill="none" stroke="${C.soft}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>`
const head = (y, s) => text(M, y, s, { size: 14, weight: 600, fill: C.ink })

const half = (W - M * 2 - 12) / 2, full = W - M * 2
writeFileSync(new URL("../docs/architecture.svg", import.meta.url), page(826, "How Flamingo is built: open map data goes through one script into four data files, which the web, iPhone, iPad and Mac apps all use", "How Flamingo is built", "One set of data, the same map on every screen.", [
  head(104, "Where the map comes from"),
  card(M, 116, half, "GTADB", ["Coast, streets, places", "CC BY 4.0"], { color: C.sun }),
  card(M + half + 12, 116, half, "GTAVIMap", ["Collectibles, shops", "Used with credit"], { color: C.sun }),
  down(M + half / 2, 200, 224), down(M + half * 1.5 + 12, 200, 224),
  card(M, 226, full, "scripts/build-data.mjs", ["Merges, checks and writes the data. No invented pins."], { solid: true }),
  down(W / 2, 290, 314),
  card(M, 316, full, "web/data", [`${d.places.length} places, ${d.missions.length} missions, ${n(count("items"))} collectible pins,`, `${n(count("spots"))} shops and things to do, and every street`], { color: C.pink }),
  down(M + half / 2, 400, 424), down(M + half * 1.5 + 12, 400, 424),
  card(M, 426, half, "Web", ["Plain JavaScript", "Works offline", "Cloudflare"]),
  card(M + half + 12, 426, half, "iPhone, iPad, Mac", ["One SwiftUI app", "Data built in", "App Store, download"]),
  down(M + half / 2, 530, 554), down(M + half * 1.5 + 12, 530, 554),
  card(M, 556, full, "Your progress", ["Stays on your device. Sign in, and it syncs", "through api.jaybulb.com to your other ones."], { color: C.pink }),
  head(674, "Before anything ships"),
  card(M, 686, half, "Web tests", ["Real taps in Chrome,", "phone and desktop"], { color: C.sun }),
  card(M + half + 12, 686, half, "App tests", ["The Mac app tests itself;", "iPhone runs on GitHub"], { color: C.sun }),
  text(M, 798, `Flamingo ${VERSION}. Unofficial fan project.`, { size: 13 }),
]))

const RELEASES = [
  ["1.0", "Nov 24", "The first map", "90 places, missions and search"],
  ["2.0", "Nov 24", "Make it yours", "Your own pins, saved places, accounts"],
  ["3.0", "Nov 27", "The real map", "The true coastline, then every street"],
  ["4.0", "Nov 27", "Plan your run", "The shortest route through a region"],
  ["4.4", "Dec 15", "The Mac app", "And all 35 robberies, with safe codes"],
  ["5.0", "Dec 15", "Find everything", `${n(count("items"))} collectibles on the map`],
  ["6.0", "Dec 15", "The whole state", "1,139 shops and services, and what's handy"],
  ["7.0", "in 10.0", "Things to do", "Races, fishing, hideouts, safes and more"],
  ["8.0", "in 10.0", "For every player", "Spanish, keyboard and screen readers"],
  ["9.0", "in 10.0", "Together", "Send a mission, share a run"],
  ["10.0", "Dec 15", "Your 100%", "The game's own checklist, and a planner"],
  ["10.1", "Dec 16", "New icons", "Easier to tell apart, and to read"],
  ["10.2", "Dec 18", "Hide found", "One tap takes what you have done off the map"],
]
const num = v => v.split(".").reduce((a, x, i) => a + Number(x) / 100 ** i, 0)
const top = 112, step = 62, X = 92, out = RELEASES.filter(r => num(r[0]) <= num(VERSION)).length, y = i => top + i * step
writeFileSync(new URL("../docs/timeline.svg", import.meta.url), page(y(RELEASES.length - 1) + 64, `Flamingo's releases, from 1.0 to ${RELEASES[out - 1][0]}${out < RELEASES.length ? ", and what's next" : ""}`, "Flamingo, so far", out < RELEASES.length ? "Filled is out. An empty ring is next." : "From the first map to your 100%.", [
  `<path d="M${X} ${y(0)}V${y(out - 1)}" stroke="${C.pink}" stroke-width="3"/>`,
  ...(out < RELEASES.length ? [`<path d="M${X} ${y(out - 1)}V${y(RELEASES.length - 1)}" stroke="${C.line}" stroke-width="3" stroke-dasharray="2 7" stroke-linecap="round"/>`] : []),
  ...RELEASES.map(([v, day, name, sub], i) => (i < out ? `<circle cx="${X}" cy="${y(i)}" r="8" fill="${C.pink}"/>` : `<circle cx="${X}" cy="${y(i)}" r="7" fill="${C.bg}" stroke="${C.soft}" stroke-width="2"/>`) +
    text(X - 20, y(i) + 1, v, { size: 17, weight: 700, fill: i < out ? C.ink : C.soft, anchor: "end" }) + (day ? text(X - 20, y(i) + 19, day, { size: 13, anchor: "end" }) : "") +
    text(X + 22, y(i) + 1, name, { size: 16, weight: 600, fill: C.ink }) + text(X + 22, y(i) + 20, sub)),
]))
console.log(`docs/architecture.svg, docs/timeline.svg: ${VERSION}, ${out} of ${RELEASES.length} out`)
