// Landing QA: screenshots at phone and desktop sizes, light and dark, and checks that every image loads.
import { chromium, devices } from "./pw.mjs"
const base = process.argv[2] || "http://localhost:8790", out = process.argv[3] || "docs/img/qa"
const b = await chromium.launch({ channel: "chrome", headless: true })
let fails = 0
for (const theme of ["light", "dark"]) for (const [name, opts] of [["desktop", { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 }], ["phone", { ...devices["iPhone 13"], deviceScaleFactor: 2 }]]) {
  const ctx = await b.newContext({ ...opts, colorScheme: theme }), p = await ctx.newPage(), errors = []
  p.on("pageerror", e => errors.push(e.message))
  await p.goto(`${base}/`); await p.waitForTimeout(3500)
  await p.screenshot({ path: `${out}/landing-${name}-${theme}.png` })
  await p.evaluate(async () => { for (let y = 0; y < document.body.scrollHeight; y += 400) { scrollTo(0, y); await new Promise(r => setTimeout(r, 120)) } for (const s of document.querySelectorAll(".shelf")) { s.scrollIntoView({ block: "center", behavior: "instant" }); for (let x = 0; x <= s.scrollWidth; x += 200) { s.scrollTo({ left: x, behavior: "instant" }); await new Promise(r => setTimeout(r, 150)) } s.scrollTo({ left: 0, behavior: "instant" }) } })
  await p.waitForTimeout(800)
  const broken = await p.evaluate(() => [...document.images].filter(i => !i.complete || !i.naturalWidth).map(i => i.currentSrc || i.src))
  const off = await p.evaluate(async () => {
    const out = [], box = e => e.getBoundingClientRect(), hit = (a, b) => a.width && b.width && a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom
    scrollTo(0, 0)
    if (document.documentElement.scrollWidth > innerWidth) out.push("the page scrolls sideways")
    const words = [...document.querySelectorAll(".hero h1, .hero-sub, .hero .btn, .chip, .dock")]
    for (const t of document.querySelectorAll(".tiles span")) for (const w of words) if (hit(box(t), box(w))) out.push(`${t.textContent} covers ${w.className || w.tagName}`)
    for (const [i, a] of words.entries()) for (const b of words.slice(i + 1)) if (hit(box(a), box(b))) out.push(`${a.className || a.tagName} covers ${b.className || b.tagName}`)
    for (const a of document.querySelectorAll('a[href^="#"]')) if (!document.querySelector(a.getAttribute("href"))) out.push(`${a.getAttribute("href")} goes nowhere`)
    const app = await (await fetch("/app/app.js", { cache: "no-store" })).text(), v = app.match(/VERSION = "([\d.]+)"/)[1]
    if (document.getElementById("version").textContent !== v) out.push(`the footer doesn't say ${v}`)
    return out
  })
  errors.push(...off)
  console.log(`${broken.length || errors.length ? "FAIL" : "PASS"} landing ${name} ${theme}${broken.length ? " broken: " + broken.join(", ") : ""}${errors.length ? " errors: " + errors.join(" | ") : ""}`)
  if (broken.length || errors.length) fails++
  await p.screenshot({ path: `${out}/landing-${name}-${theme}-full.png`, fullPage: true })
  await ctx.close()
}
await b.close(); process.exit(fails ? 1 : 0)
