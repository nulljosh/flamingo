// A mission from one phone to another: send it, open the link, accept it, tick it off. Broken and hostile links do nothing.
import { chromium, devices } from "./pw.mjs"
import { encodeMission } from "../web/app/share.js"
const B = `${process.argv[2] || "http://localhost:8790"}/app/`, out = process.argv[3] || "docs/img/qa"
let fails = 0
const ok = (c, t, x = "") => { if (!c) fails++; console.log(c ? "PASS" : "FAIL", t, x) }
const b = await chromium.launch({ channel: "chrome", headless: true })
for (const theme of ["light", "dark"]) {
  const ctx = await b.newContext({ ...devices["iPhone 13"], colorScheme: theme, permissions: ["clipboard-read", "clipboard-write"] }), p = await ctx.newPage(), errs = []
  p.on("pageerror", e => errs.push(e.message))
  await p.addInitScript(() => { navigator.share = undefined })
  // send
  await p.goto(B); await p.waitForTimeout(1500); await p.click("#hintOk"); await p.waitForTimeout(400)
  await p.evaluate(() => { const f = window.flamingo, s = f.view.s * 4; f.setView({ s, x: innerWidth / 2 - 700 * s, y: innerHeight * .3 - 640 * s }) }); await p.waitForTimeout(300)
  const at = await p.evaluate(() => { for (let y = 160; y < 420; y += 12) for (let x = 90; x < 300; x += 12) { const clear = [[0,0],[20,0],[-20,0],[0,20],[0,-20]].every(([a,b]) => !document.elementFromPoint(x + a, y + b)?.closest(".pin, .cluster, .rcard, #chips, button")); if (clear) return [x, y] } })
  await p.mouse.move(...at); await p.mouse.down(); await p.waitForTimeout(750); await p.mouse.up(); await p.waitForTimeout(700)
  await p.fill("#pinName", "Bring the fast car"); await p.fill("#pinNote", "Meet me on the beach. Don't scratch it."); await p.click("#pinSend"); await p.waitForTimeout(400)
  await p.fill("#sendMe", "Josh"); await p.screenshot({ path: `${out}/phone-send-${theme}.png` })
  await p.click("#sendGo"); await p.waitForTimeout(200); const url = await p.evaluate(() => navigator.clipboard.readText())
  ok(url.includes("/app/#go/") && url.endsWith("/Josh"), `${theme} link copied`, url)
  // receive, on another phone
  const c2 = await b.newContext({ ...devices["iPhone 13"], colorScheme: theme }), q = await c2.newPage(); q.on("pageerror", e => errs.push(e.message))
  await q.goto(url); await q.waitForTimeout(2500); await q.screenshot({ path: `${out}/phone-mission-${theme}.png` })
  ok((await q.textContent(".mcard h2")) === "Bring the fast car" && (await q.textContent(".mcard .by")) === "Mission from Josh", `${theme} card`)
  ok(await q.isVisible(".pin.guest"), `${theme} its pin is on the map`)
  ok((await q.evaluate(() => JSON.parse(localStorage.getItem("flamingo.v1") || "{}").pins || [])).length === 0, `${theme} nothing saved yet`)
  await q.click("#goNo"); await q.waitForTimeout(400); ok(!(await q.locator(".pin.guest").count()), `${theme} Not now clears it`)
  await q.goto("about:blank"); await q.goto(url); await q.waitForTimeout(1500); await q.click("#goYes"); await q.waitForTimeout(500)
  ok((await q.textContent("#sheetBody .ph p")).startsWith("Mission from Josh"), `${theme} accepted`)
  await q.click("#pinDone"); await q.waitForTimeout(400); await q.screenshot({ path: `${out}/phone-missionpassed-${theme}.png` }); ok((await q.textContent("#pinDone")) === "Mission passed", `${theme} passed`)
  await q.goto("about:blank"); await q.goto(url); await q.waitForTimeout(1500); ok(await q.isVisible("#pinDone.on"), `${theme} the same link opens the kept mission`)
  ok((await q.evaluate(() => JSON.parse(localStorage.getItem("flamingo.v1")).pins)).length === 1, `${theme} kept once`)
  // hostile and broken links
  for (const [n, h] of [["broken", "go/10/%E0%A4"], ["junk", "go/x/y"], ["percent", "%E0%A4%A"]]) { await q.goto("about:blank"); await q.goto(B + "#" + h); await q.waitForTimeout(900); ok(n === "percent" || (await q.textContent("#sheetBody")).includes("doesn't work"), `${theme} ${n} link`) }
  await q.goto("about:blank"); await q.goto(B + "#go/" + encodeMission({ x: 700, y: 640, name: "<img src=x onerror=window.bad=1>", note: "<script>window.bad=1</script>" + "x".repeat(400), from: "<b>Mal</b>" })); await q.waitForTimeout(1200)
  ok(!(await q.evaluate(() => window.bad)) && !(await q.locator(".mcard img, .mcard script, .mcard b").count()), `${theme} a nasty link is only text`)
  ok(!errs.length, `${theme} no errors`, errs.join("|"))
}
await b.close(); console.log(fails ? `${fails} FAILED` : "ALL PASS"); process.exit(fails ? 1 : 0)
