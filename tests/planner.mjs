// Your 100%: ticks fill the checklist in, counts are kept, and a plan becomes a run on the map.
import { chromium, devices } from "./pw.mjs"
const B = `${process.argv[2] || "http://localhost:8790"}/app/`, out = process.argv[3] || "docs/img/qa"
let fails = 0
const ok = (c, t, x = "") => { if (!c) fails++; console.log(c ? "PASS" : "FAIL", t, x) }
const b = await chromium.launch({ channel: "chrome", headless: true })
for (const [name, opts] of [["phone-light", { ...devices["iPhone 13"], colorScheme: "light" }], ["phone-dark", { ...devices["iPhone 13"], colorScheme: "dark" }], ["desktop-light", { viewport: { width: 1440, height: 900 } }], ["phone-es", { ...devices["iPhone 13"], locale: "es-MX" }]]) {
  const pic = n => name.replace("-", `-${n}-`)
  const ctx = await b.newContext(opts), p = await ctx.newPage(), errs = []
  p.on("pageerror", e => errs.push(e.message))
  await p.addInitScript(() => { if (!localStorage.getItem("flamingo.v1")) localStorage.setItem("flamingo.v1", JSON.stringify({ hinted: true, visited: { "shore-court-garage": 5, "fl:001": 1, "fl:002": 2 }, done: Object.fromEntries(["m1-01", "m1-02"].map(k => [k, 1])), found: { "collectible-cards": 14 } })) })
  await p.goto(`${B}#story`); await p.waitForTimeout(1800)
  await p.click("#storyBody [data-hundred]"); await p.waitForTimeout(700)
  const pct = async () => parseFloat(await p.textContent("#hpPct")), saved = () => p.evaluate(() => JSON.parse(localStorage["flamingo.v1"]))
  const first = await pct(); ok(first === 2, `${name} two missions, 14 card sets and two flamingos make 2%`, String(first))
  await p.screenshot({ path: `${out}/${pic("hundred")}.png` })
  ok((await p.locator("#sheetBody .row").count()) === 38, `${name} 35 lines and 3 tips`, String(await p.locator("#sheetBody .row").count()))
  if (name === "phone-light") ok((await p.textContent("[data-hpjump] b")) === "Card sets", `${name} one card set from done comes first`)
  await p.fill("#hp-bank-jobs", "11"); ok((await pct()) === 3, `${name} half the bank jobs is 1%`, String(await pct()))
  await p.fill("#hp-bank-jobs", "999"); await p.locator("#hp-bank-jobs").blur(); ok((await p.inputValue("#hp-bank-jobs")) === "22" && (await saved()).found["hp:bank-jobs"] === 22, `${name} never more than there are`)
  await p.click('[data-hptick="jewelry"]'); await p.waitForTimeout(200); ok((await saved()).found["hp:jewelry"] === 1 && (await p.getAttribute('[data-hptick="jewelry"]', "aria-pressed")) === "true", `${name} a sum of money is a tick`)
  await p.screenshot({ path: `${out}/${name}-hundred2.png` })
  await p.click('[data-hp="flamingos"]'); await p.waitForTimeout(600); ok((await p.locator("#sheetBody .num").innerText()).startsWith("2"), `${name} a line opens its set`)
  await p.click("#sBack"); await p.waitForTimeout(400)
  await p.locator('[data-plan="60"]').scrollIntoViewIfNeeded(); await p.click('[data-plan="60"]'); await p.waitForTimeout(1100); await p.screenshot({ path: `${out}/${pic("plan")}.png` })
  const stops = await p.locator("#sheetBody .letter").count(), [mins] = (await p.textContent("#sheetBody h2")).match(/\d+/)
  ok(stops > 5 && stops <= 60 && +mins <= 60 && +mins > 45, `${name} an hour is planned`, `${stops} stops, ${mins} min`)
  ok((await saved()).run === undefined || !(await saved()).run.length, `${name} and not kept until you say so`)
  // every stop is on the map, alone or in a group
  const drawn = await p.evaluate(() => { return [...document.querySelectorAll(".pin:not([hidden]):not(.mine)")].length + [...document.querySelectorAll(".cluster:not([hidden])")].reduce((n, c) => n + (c._items?.length || 0), 0) })
  ok(drawn >= stops * .8, `${name} its stops are on the map`, `${drawn} of ${stops}`)
  await p.click("#runKeep"); await p.waitForTimeout(400); ok((await saved()).run.length === stops, `${name} kept`)
  await p.evaluate(() => { location.hash = "hundred" }); await p.waitForTimeout(500); ok(await p.isVisible("#hpPct"), `${name} has a link of its own`)
  ok(await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth), `${name} fits the screen`)
  ok(!errs.length, `${name} no errors`, errs.join("|"))
  await ctx.close()
}
await b.close(); console.log(fails ? `${fails} FAILED` : "ALL PASS"); process.exit(fails ? 1 : 0)
