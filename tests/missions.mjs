// A mission from one phone to another: send it, open the link, accept it, tick it off. Broken and hostile links do nothing.
import { chromium, devices } from "./pw.mjs"
import { encodeMission } from "../web/app/share.js"
const B = `${process.argv[2] || "http://localhost:8790"}/app/`, out = process.argv[3] || "docs/img/qa"
let fails = 0
const ok = (c, t, x = "") => { if (!c) fails++; console.log(c ? "PASS" : "FAIL", t, x) }
const b = await chromium.launch({ channel: "chrome", headless: true })
for (const theme of ["light", "dark"].filter(t => !process.env.PART || t === process.env.PART)) {   // PART=light or dark: half of it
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
  // a run: add stops, share it, open it on another phone, keep it
  const run = () => p.evaluate(() => JSON.parse(localStorage.getItem("flamingo.v1")).run)
  for (const id of ["shore-court-garage", "fl:003", "lake-leonida"]) { await p.evaluate(id => window.flamingo.openPlace(id, { fromMap: true }), id); await p.waitForTimeout(500); await p.click("#addRun") }
  ok((await run()).join() === "shore-court-garage,fl:003,lake-leonida", `${theme} three stops in order`, (await run()).join())
  await p.screenshot({ path: `${out}/phone-addstop-${theme}.png` })
  await p.click("#addRun"); ok((await run()).length === 2, `${theme} a second tap takes it out`); await p.click("#addRun")
  await p.click("#sClose"); await p.click("#searchBtn"); await p.waitForTimeout(400); await p.click("[data-run]"); await p.waitForTimeout(700)
  ok((await p.textContent("#sheetBody h2")) === "Your run" && (await p.locator("#sheetBody .letter").count()) === 3, `${theme} your run, from the search`)
  await p.click("#runSort"); await p.waitForTimeout(300); ok((await run()).length === 3 && (await p.locator("#sheetBody .letter").count()) === 3, `${theme} shortest order keeps every stop`, (await run()).join())
  await p.click("#runShare"); await p.waitForTimeout(200); const runUrl = await p.evaluate(() => navigator.clipboard.readText()), sent = await run()
  ok(/#run\/[\w-]{15}$/.test(runUrl), `${theme} run link copied`, runUrl)
  await q.goto("about:blank"); await q.goto(runUrl); await q.waitForTimeout(3000); ok(!(await q.locator(".hint").count()), `${theme} no welcome card behind a shared run`); await q.screenshot({ path: `${out}/phone-run-${theme}.png` })
  const theirs = () => q.evaluate(() => JSON.parse(localStorage.getItem("flamingo.v1")).run || [])
  ok((await q.textContent("#sheetBody h2")) === "A run from a friend" && (await q.locator("#sheetBody .letter").count()) === 3 && (await theirs()).length === 0, `${theme} the friend sees it, and nothing is saved`)
  ok(await q.evaluate(() => document.querySelector("#route").getAttribute("d").split("L").length === 3), `${theme} its line is on the map`)
  await q.click("#runKeep"); await q.waitForTimeout(500); ok((await theirs()).join() === sent.join() && (await q.textContent("#sheetBody h2")) === "Your run", `${theme} kept, in the same order`)
  await q.click("#runClear"); await q.waitForTimeout(300); ok((await theirs()).length === 0 && !(await q.isVisible("#sheet.open")), `${theme} cleared`)
  await q.goto("about:blank"); await q.goto(B + "#run/%3Cimg%3E"); await q.waitForTimeout(3000); ok((await q.textContent("#sheetBody h2")) === "This link doesn't work", `${theme} a bad run link says so`)
  // a region's route can be kept
  await p.evaluate(() => { location.hash = "region/ambrosia" }); await p.waitForTimeout(700); await p.click("#plan"); await p.waitForTimeout(900); await p.click("#keepRoute"); await p.waitForTimeout(600)
  ok((await run()).length > 4 && (await p.textContent("#sheetBody h2")) === "Your run", `${theme} a route becomes your run`)
  // a wrong pin: the cross starts on the pin, and the email says where it should go
  await p.evaluate(() => { location.hash = "report/lake-leonida" }); await p.waitForTimeout(900)
  const mail = async () => { await p.evaluate(() => { const a = document.querySelector("#wrongMail"); a.addEventListener("click", e => e.preventDefault()); a.click() }); return decodeURIComponent(await p.getAttribute("#wrongMail", "href")) }
  ok(await p.isVisible("#cross") && !(await mail()).includes("Should be"), `${theme} the cross starts on the pin`)
  await p.evaluate(() => { const f = window.flamingo; f.setView({ ...f.view, x: f.view.x - 60 }) }); await p.waitForTimeout(200); await p.screenshot({ path: `${out}/phone-report-${theme}.png` })
  ok(/Pin: Lake Leonida \(lake-leonida\)[\s\S]*Should be: [\d.]+, [\d.]+ \(\d+ m away\)/.test(await mail()), `${theme} the email says where it belongs`, (await mail()).slice(0, 220).replace(/\n/g, " / "))
  await p.click('[data-what="1"]'); ok(!(await p.locator("#cross").count()) && (await mail()).includes("The name is wrong"), `${theme} another reason needs no cross`)
  await p.click("#sClose"); await p.waitForTimeout(200); ok(!(await p.locator("#cross").count()), `${theme} the cross goes with the card`)
  ok(!errs.length, `${theme} no errors`, errs.join("|"))
}
await b.close(); console.log(fails ? `${fails} FAILED` : "ALL PASS"); process.exit(fails ? 1 : 0)
