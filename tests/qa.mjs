// Headless QA: drives the web app in Chrome (Playwright, channel "chrome"), checks it, and saves screenshots.
// node tests/qa.mjs [baseUrl] [outDir]     default http://localhost:8790  docs/img/qa
// Prints PASS/FAIL per check and exits non-zero on any failure. PART=light, dark or rest runs a third of it (GitHub runs them side by side).
import { mkdirSync, readFileSync } from "node:fs"
import { chromium, devices } from "./pw.mjs"

const base = process.argv[2] || "http://localhost:8790", out = process.argv[3] || "docs/img/qa"
mkdirSync(out, { recursive: true })
let fails = 0
const check = (ok, name, extra = "") => { console.log(`${ok ? "PASS" : "FAIL"} ${name}${extra ? "  " + extra : ""}`); if (!ok) fails++ }

const browser = await chromium.launch({ channel: "chrome", headless: true })
async function phone(theme) {
  const ctx = await browser.newContext({ ...devices["iPhone 13"], colorScheme: theme, deviceScaleFactor: 3 })
  const page = await ctx.newPage(), errors = []
  page.on("pageerror", e => errors.push(e.message)); page.on("console", m => m.type() === "error" && errors.push(m.text()))
  await page.goto(`${base}/app/`); await page.waitForSelector(".rcard"); await page.waitForTimeout(1300)
  check(await page.isVisible(".hint"), `${theme}: first-run hint shows`)
  await page.screenshot({ path: `${out}/phone-hint-${theme}.png` })
  await page.click("#hintOk"); await page.waitForTimeout(400)
  return { ctx, page, errors }
}
const shot = (page, name) => page.screenshot({ path: `${out}/${name}.png` })

const PART = process.env.PART
for (const theme of ["light", "dark"].filter(t => !PART || t === PART)) {
  const { ctx, page, errors } = await phone(theme)
  check((await page.locator(".rcard:not(.hide)").count()) === 6, `${theme}: overview shows six region cards`)
  check((await page.evaluate(() => document.documentElement.dataset.theme)) === theme, `${theme}: theme follows the system`)
  await shot(page, `phone-map-${theme}`)

  // streets: only highways from far out, every street once you zoom in
  await page.waitForSelector("#streets .street", { state: "attached" })
  const drawn = () => page.evaluate(() => ["street", "highway"].map(c => [...document.querySelectorAll("#streets ." + c)].filter(e => getComputedStyle(e).visibility === "visible").length))
  const [far, main] = await drawn()
  check(far === 0 && main > 5, `${theme}: the overview shows highways but not every street`, `${far} streets, ${main} highways`)

  // tap a region card: it zooms in and the pins appear
  await page.locator(".rcard", { hasText: "Grassrivers" }).click(); await page.waitForTimeout(900)
  check((await page.locator(".pin:not([hidden])").count()) >= 4, `${theme}: tapping a region shows its pins`)
  const clash = await page.evaluate(() => { const hit = (a, b) => a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top, pins = [...document.querySelectorAll(".pin:not([hidden]), .cluster:not([hidden])")].map(e => e.getBoundingClientRect())
    return [...document.querySelectorAll(".rlabel:not(.hide)")].filter(l => pins.some(p => hit(l.getBoundingClientRect(), p))).map(l => l.textContent) })
  check(clash.length === 0, `${theme}: region names don't sit under pins`, clash.join(" | "))
  await shot(page, `phone-region-${theme}`)
  // zoom into Vice City: pins split out of clusters and labels show
  await page.evaluate(() => { const f = window.flamingo, w = innerWidth, h = innerHeight, s = f.view.s * 5.2; f.setView({ s, x: w / 2 - 866 * s, y: h * .42 - 612 * s }) })
  await page.waitForTimeout(500)
  check((await page.locator(".plabel:not([hidden])").count()) > 3, `${theme}: labels show when zoomed in`)
  const cut = await page.evaluate(() => [...document.querySelectorAll(".plabel:not([hidden])")].filter(l => { const r = l.getBoundingClientRect(), p = r.left < innerWidth - 40; return p && r.right > innerWidth && r.width < innerWidth - 80 && r.left - r.width - 42 > 4 }).map(l => l.textContent))
  check(cut.length === 0, `${theme}: labels aren't cut off at the edge`, cut.join(" | "))
  check((await drawn())[0] > 5, `${theme}: streets show when zoomed in`)
  await shot(page, `phone-vicecity-${theme}`)

  // collectibles with pins: the set on the map, a tick, one of them, back to the set, and the chip that puts them away
  await page.click('.chip[data-c="collectible"]'); await page.click('[data-coll="cocaine-flamingos"]'); await page.waitForTimeout(800)
  check((await page.locator("[data-hit]").count()) === 125 && (await page.locator(".pin:not([hidden]), .cluster:not([hidden])").count()) > 8, `${theme}: a set lists all its pins and shows them`)
  const under = await page.evaluate(() => { const t = document.querySelector("#sheet").getBoundingClientRect().top; return [...document.querySelectorAll(".pin:not([hidden]), .cluster:not([hidden])")].filter(p => p.getBoundingClientRect().top > t).length })
  check(under === 0, `${theme}: none of them hide under the sheet`, `${under} hidden`)
  await shot(page, `phone-set-${theme}`)
  await page.click('[data-hit="fl:003"]')
  check((await page.locator(".stepper .num").innerText()).startsWith("1"), `${theme}: ticking one counts`)
  await page.click('#sheet [data-place="fl:003"]'); await page.waitForTimeout(800)
  check((await page.locator("#sheet h2").innerText()) === "Flamingo 3" && (await page.locator("#nearby .row").count()) === 3, `${theme}: one opens with the next nearest`)
  await shot(page, `phone-find-${theme}`)
  await page.click("#visit"); await page.click("#sBack"); await page.waitForTimeout(300)
  check((await page.locator("#sheet h2").innerText()) === "Cocaine flamingos" && (await page.locator(".stepper .num").innerText()).startsWith("0"), `${theme}: unticked, and back to the set`)
  await page.click("#inc"); await page.click('[data-hit="fl:001"]'); await page.click("#dec"); await page.click("#dec")
  check((await page.locator(".stepper .num").innerText()).startsWith("1"), `${theme}: a count by hand never drops below the ticks`)
  await page.click('[data-hit="fl:001"]'); await page.evaluate(() => { const s = JSON.parse(localStorage["flamingo.v1"]); if (Object.keys(s.visited).some(k => k.includes(":"))) throw new Error("a tick stayed") })
  await page.click("#dec"); await page.click("#sClose"); await page.click('.chip[data-c="set:cocaine-flamingos"]'); await page.waitForTimeout(300)
  check((await page.locator('.pin:not([hidden])[aria-label^="Flamingo "]').count()) === 0, `${theme}: the chip puts them away`)

  // shops: one kind fills the map and its list, can stay on with everything else, and has no tick
  await page.click('.chip[data-c="service"]'); await page.waitForTimeout(300)
  check((await page.locator("[data-set]").count()) === 22, `${theme}: shops lists 22 kinds`)
  await shot(page, `phone-shops-${theme}`)
  await page.click('[data-set="gas"]'); await page.waitForTimeout(800)
  check((await page.locator("#sheetBody [data-place]").count()) === 57 && (await page.locator(".pin:not([hidden]), .cluster:not([hidden])").count()) > 8, `${theme}: gas stations are listed and on the map`)
  await shot(page, `phone-gas-${theme}`)
  await page.click('[data-on="gas"]'); await page.click("#sClose"); await page.click('.chip[data-c="set:gas"]'); await page.waitForTimeout(300)
  await page.evaluate(() => window.flamingo.openPlace("shore-court-garage")); await page.waitForTimeout(800)
  const mixed = await page.evaluate(() => { const l = [...document.querySelectorAll(".pin:not([hidden])")].map(e => e.getAttribute("aria-label")); return [l.some(x => x.endsWith("Gas station")), l.some(x => !x.endsWith("Gas station"))] })
  check(mixed.every(Boolean), `${theme}: a kind of shop stays on the map with the places`, mixed.join())
  const handy = (await page.locator("#handy .row small").allInnerTexts()).map(t => parseFloat(t) * (/^[\d.]+ km/.test(t) ? 1000 : 1))
  check(handy.length === 5 && handy.every((m, i) => !i || m >= handy[i - 1] - 50), `${theme}: a place lists the closest gas, spray, guns, cash and mods`, handy.join(" | "))
  await page.evaluate(() => document.querySelector("#handy").scrollIntoView({ block: "center" })); await shot(page, `phone-handy-${theme}`)
  await page.locator("#handy .row").first().click(); await page.waitForTimeout(500)
  check((await page.locator("#visit").count()) === 0 && (await page.locator("#fav").count()) === 1, `${theme}: a shop can be saved but not ticked`)
  await page.click("#sBack"); await page.waitForTimeout(300)
  check((await page.textContent("#sheetBody h2")) === "Shore Court Garage", `${theme}: back from a shop goes to the place`)
  await page.click("#sClose"); await page.click("#layers"); await page.waitForTimeout(300); await page.click('[data-on="gas"]')
  check((await page.evaluate(() => JSON.parse(localStorage["flamingo.v1"]).on.length)) === 0, `${theme}: Layers takes it off again`)
  await page.click("#sClose"); await page.click("#searchBtn"); await page.fill("#q", "petrol"); await page.waitForTimeout(250)
  check((await page.locator('#sheetBody [data-set="gas"]').count()) === 1, `${theme}: "petrol" finds gas stations`)
  await page.fill("#q", "ocean beach"); await page.waitForTimeout(250)
  const unlettered = await page.evaluate(() => [...document.querySelectorAll("#sheetBody .sec")].find(s => s.textContent === "Places").nextElementSibling.querySelectorAll(".row b:not(:has(.letter))").length)
  check(unlettered === 0, `${theme}: a search letters the places before the shops`, `${unlettered} places without a letter`)
  await page.fill("#q", "247 gas west kalaga"); await page.waitForTimeout(250)
  check((await page.locator("#sheetBody .row b").allInnerTexts()).filter(x => x.endsWith("247 Gas, West Kalaga")).length === 1, `${theme}: a shop that's also a place is listed once`)
  await page.click("#sClose")
  // a place that's also a gun store: back goes to the gun stores, and it stays hidden once it's visited
  await page.evaluate(() => { location.hash = "layer/guns" }); await page.waitForTimeout(700)
  await page.click('#sheetBody [data-place="rodgers-ranch"]'); await page.waitForTimeout(500); await page.click("#sBack"); await page.waitForTimeout(300)
  check((await page.textContent("#sheetBody h2")) === "Gun stores", `${theme}: back from a place that's a shop goes to its list`)
  await page.click("#sClose"); await page.click('.chip[data-c="set:guns"]'); await page.waitForTimeout(300)

  // things to do: kinds with a tick, the closest from any place, and secrets behind the spoiler switch
  await page.click('.chip[data-c="todo"]'); await page.waitForTimeout(300)
  check((await page.locator("[data-set]").count()) === 15 && (await page.locator('[data-set="secret"]').count()) === 0, `${theme}: things to do lists 15 kinds and no secrets`)
  await shot(page, `phone-todo-${theme}`)
  await page.click('[data-set="hideout"]'); await page.waitForTimeout(800)
  await shot(page, `phone-hideouts-${theme}`)
  await page.locator("#sheetBody [data-hit]").first().click(); await page.waitForTimeout(150)
  check((await page.textContent("#sheetBody .fine")).startsWith("1 of 40 cleared"), `${theme}: clearing a hideout counts`)
  await page.locator("#sheetBody [data-hit]").first().click()
  const chip = await page.locator('.chip[data-c="set:hideout"]').boundingBox()
  check(chip.x >= 0 && chip.x + chip.width < 390, `${theme}: the chip that closes a set is in view`, JSON.stringify(chip))
  await page.click("#sClose"); await page.click('.chip[data-c="set:hideout"]'); await page.evaluate(() => window.flamingo.openPlace("shore-court-garage")); await page.waitForTimeout(800)
  check((await page.locator("#todo .row").count()) === 4, `${theme}: a place lists four things to do nearby`)
  await page.click("#sClose"); await page.click("#searchBtn"); await page.fill("#q", "easter egg"); await page.waitForTimeout(250)
  check((await page.locator('[data-set="secret"]').count()) === 0, `${theme}: secrets stay out of search`)
  await page.click("#sClose")

  // plan a route through a region: numbered stops joined by a line, and the sheet lists them in order
  await page.evaluate(() => { location.hash = "region/port-gellhorn" }); await page.waitForTimeout(800)
  check((await page.locator("#sheetBody .letter").count()) === 0, `${theme}: a region's list has no stray numbers`)
  await page.click("#plan"); await page.waitForTimeout(1000)
  const piled = await page.evaluate(() => { const c = [...document.querySelectorAll(".pin:not([hidden])")].map(e => e.getBoundingClientRect()); let n = 0; c.forEach((a, i) => c.slice(i + 1).forEach(b => { if (Math.abs(a.left - b.left) < 28 && Math.abs(a.top - b.top) < 28) n++ })); return n })
  check(piled === 0, `${theme}: route stops don't pile up`, `${piled} overlaps`)
  const odd = await page.evaluate(() => [...document.querySelectorAll(".cluster:not([hidden])")].filter(c => { const s = getComputedStyle(c); return c.offsetWidth > 44 || s.padding !== "0px" || s.backgroundColor === getComputedStyle(document.querySelector(".sheet .group") || c).backgroundColor }).map(c => `${c.textContent} ${c.offsetWidth}px`))
  check(odd.length === 0, `${theme}: groups of any size are drawn as pins`, odd.join(" | "))
  check((await page.locator(".pin.lettered:not([hidden])").count()) >= 3, `${theme}: a route numbers its stops`)
  check(((await page.getAttribute("#route", "d")) || "").length > 10, `${theme}: a route draws its line`)
  check(/stops · about [\d.]+ km/.test(await page.locator(".ph p").first().innerText()), `${theme}: a route says how far it is`)
  await shot(page, `phone-route-${theme}`)
  await page.click("#sClose"); await page.waitForTimeout(400)
  check(((await page.getAttribute("#route", "d")) || "") === "", `${theme}: closing the route clears the line`)

  // layers: hide a category and its pins go; show all brings them back
  await page.click("#layers"); await page.waitForTimeout(500)
  check((await page.locator("[data-layer]").count()) >= 10, `${theme}: layers lists the categories`)
  await shot(page, `phone-layers-${theme}`)
  const before = await page.locator(".pin:not([hidden]), .cluster:not([hidden])").count()
  await page.click("#hideAll"); await page.waitForTimeout(300)
  check((await page.locator(".pin:not([hidden]), .cluster:not([hidden])").count()) === 0 || before === 0, `${theme}: hide all clears the map`)
  await page.locator("[data-layer='safehouse']").click(); await page.waitForTimeout(200)
  check((await page.getAttribute("[data-layer='safehouse']", "aria-checked")) === "true", `${theme}: one layer switches back on`)
  await page.click("#showAll"); await page.waitForTimeout(200)
  await page.click("#sClose"); await page.waitForTimeout(300)
  // robberies: the chip shows only shops, and the list ticks without leaving it
  await page.evaluate(() => { location.hash = "list/robbery" }); await page.waitForTimeout(800)
  check((await page.locator("#sheetBody .shop").count()) === 35, `${theme}: robberies lists all 35 shops`)
  await page.locator("[data-hit='avery-pawn']").click(); await page.waitForTimeout(150)
  check((await page.textContent("#hitCount")).startsWith("1 of 35 hit"), `${theme}: ticking a shop counts the hit`)
  await shot(page, `phone-robberies-${theme}`)
  await page.locator("[data-place='donovan-banks']").click(); await page.waitForTimeout(800)
  check((await page.textContent("#sheetBody .code")).includes("0104") && (await page.textContent("#visit")).includes("Mark hit"), `${theme}: a shop shows its safe code and its own tick`)
  await shot(page, `phone-shop-${theme}`)
  await page.click("#sBack"); await page.waitForTimeout(300); await page.locator("[data-hit='avery-pawn']").click(); await page.waitForTimeout(150)
  check((await page.textContent("#hitCount")).startsWith("0 of 35"), `${theme}: unticking a shop takes the hit back`)
  await page.click("#sClose"); await page.locator(".chip.all").click(); await page.waitForTimeout(400)
  // 10.2.0: "Hide found" on the map is Settings' "Hide visited places", one tap each way
  const shown = () => page.locator(".pin:not([hidden])").count(), pinsBefore = await shown()
  await page.locator(".chip.hide").click(); await page.waitForTimeout(300)
  check((await page.locator(".chip.hide").getAttribute("aria-checked")) === "true" && (await shown()) <= pinsBefore, `${theme}: Hide found switches on from the map`)
  await page.locator(".chip.hide").click(); await page.waitForTimeout(300)
  check((await page.locator(".chip.hide").getAttribute("aria-checked")) === "false" && (await shown()) === pinsBefore, `${theme}: Hide found switches back off`)
  // search
  await page.click("#searchBtn"); await page.waitForTimeout(500)
  await shot(page, `phone-browse-${theme}`)
  await page.fill("#q", "garage"); await page.waitForTimeout(300)
  const n = await page.locator("#sheetBody [data-place]").count()
  check(n >= 2, `${theme}: search "garage" finds garages`, `${n} results`)
  await shot(page, `phone-search-${theme}`)
  await page.click("#showHits"); await page.waitForTimeout(800)
  check(await page.evaluate(() => document.querySelector("#sheet").classList.contains("peek")), `${theme}: Show on the map folds the sheet down`)
  check((await page.locator(".pin.lettered:not([hidden])").count()) >= 4, `${theme}: search results stay on the map as lettered pins`)
  await shot(page, `phone-searchmap-${theme}`)
  // checks what is drawn, not the attribute: a hidden pin must not render
  const strays = await page.evaluate(() => [...document.querySelectorAll(".pin:not(.lettered), .cluster")].filter(b => b.getBoundingClientRect().width > 0).map(b => b.getAttribute("aria-label")))
  check(strays.length === 0, `${theme}: only search matches show on the map`, strays.join(" | "))

  // a place card
  await page.locator("#sheetBody [data-place='shore-court-garage']").click(); await page.waitForTimeout(900)
  check((await page.textContent("#sheetBody h2")) === "Shore Court Garage", `${theme}: place card opens`)
  check((await page.locator(".pin.sel").count()) === 1, `${theme}: the pin is selected on the map`)
  const [pinBox, sheetBox, chipBox] = await Promise.all([".pin.sel", "#sheet", "#chips"].map(q => page.locator(q).boundingBox()))
  check(pinBox.y > chipBox.y + chipBox.height - 12 && pinBox.y + pinBox.height < sheetBox.y, `${theme}: the pin stays in view above its card`, `pin ${Math.round(pinBox.y)}, card ${Math.round(sheetBox.y)}`)
  await page.click("#visit"); await page.waitForTimeout(200)
  check((await page.textContent("#visit")).includes("Visited"), `${theme}: mark visited`)
  await shot(page, `phone-place-${theme}`)

  // settings
  await page.click("#tabSettings"); await page.waitForTimeout(500)
  check(await page.isVisible("#settings h1"), `${theme}: settings tab`)
  check((await page.textContent(".stat b")).startsWith("1"), `${theme}: progress counts the visit`)
  await shot(page, `phone-settings-${theme}`)
  // story: the checklist and the save-% guess
  await page.click("#tabStory"); await page.waitForTimeout(400)
  check(await page.isVisible("#story h1"), `${theme}: story tab`)
  await page.locator("#pct").pressSequentially("45"); await page.waitForTimeout(150)
  check((await page.inputValue("#pct")) === "45", `${theme}: typing a save % keeps the digits in order`)
  await page.fill("#pct", "30"); await page.waitForTimeout(200)
  check((await page.textContent("#guessOut")).includes("55 of 91"), `${theme}: 30% guesses 55 of 91 missions`)
  await page.click("#applyGuess"); await page.waitForTimeout(200)
  check((await page.textContent("#storyBody .num")).startsWith("55"), `${theme}: applying the guess ticks 55 missions`)
  await page.locator("[data-done='m3-02']").click(); await page.waitForTimeout(150)
  check((await page.textContent("#storyBody .num")).startsWith("54"), `${theme}: tapping a mission unticks it`)
  await page.evaluate(() => document.querySelector("#story").scrollTo(0, 0)); await page.waitForTimeout(200)
  await shot(page, `phone-story-${theme}`)
  await page.evaluate(() => { const r = document.querySelector(".row.nextup"); document.querySelector("#story").scrollTo(0, r.offsetTop - 260) }); await page.waitForTimeout(250)
  await shot(page, `phone-checklist-${theme}`)
  await page.click("#tabMap"); await page.waitForTimeout(400)
  check(await page.isVisible("#sheet.open"), `${theme}: map tab brings the sheet back`)
  // what's left: from Story, one list by region that shrinks as you tick
  await page.click("#tabStory"); await page.waitForTimeout(300)
  const leftText = await page.textContent("#storyBody [data-left] small")
  await page.click("#storyBody [data-left]"); await page.waitForTimeout(500)
  const leftRows = await page.locator("#sheetBody [data-place]").count()
  const gap = await page.evaluate(() => { const r = s => document.querySelector(s).getBoundingClientRect(), t = r("#sheetBody h2"), x = r("#sClose"); return { level: Math.abs(t.top - x.top), clear: x.left - t.right } })
  check(gap.level < 24 && gap.clear > -1, `${theme}: the close button sits beside the title, not over it`, JSON.stringify(gap))
  check(leftRows > 50 && leftText.startsWith(`${leftRows} places`) && leftText.includes("37 missions"), `${theme}: What's left lists every unfinished place`, `${leftText} / ${leftRows} rows`)
  check((await page.locator("#sheetBody [data-place='shore-court-garage']").count()) === 0, `${theme}: a visited place isn't in What's left`)
  await shot(page, `phone-left-${theme}`)

  // your own pin: long-press the map, name it, it stays on the map
  await page.click("#sClose"); await page.waitForTimeout(300)
  await page.evaluate(() => { const f = window.flamingo, w = innerWidth, h = innerHeight, s = f.view.s; f.setView({ s, x: w / 2 - 520 * s, y: h * .42 - 300 * s }) }); await page.waitForTimeout(300)
  await page.mouse.move(200, 320); await page.mouse.down(); await page.waitForTimeout(750); await page.mouse.up(); await page.waitForTimeout(600)
  check(await page.isVisible("#pinName"), `${theme}: long-press drops a pin and opens it`)
  await page.fill("#pinName", "Hidden stash"); await page.locator("#pinNote").pressSequentially("Check the a-band/or tower"); await page.waitForTimeout(200)
  check((await page.inputValue("#pinNote")) === "Check the a-band/or tower", `${theme}: typing a note never triggers map shortcuts`)
  check((await page.locator(".pin.mine").count()) === 1, `${theme}: the pin is on the map`)
  const near = await page.locator("#nearby .row small").allInnerTexts()
  const metres = near.map(t => parseFloat(t) * (/^[\d.]+ km/.test(t) ? 1000 : 1))
  check(near.length === 5 && metres.every((m, i) => m > 0 && (!i || m >= metres[i - 1] - 50)), `${theme}: a dropped pin lists the five nearest things left, closest first`, near.join(" | "))
  await shot(page, `phone-mypin-${theme}`)
  await page.evaluate(() => document.querySelector("#nearby").scrollIntoView({ block: "start" })); await page.waitForTimeout(200)
  await shot(page, `phone-nearby-${theme}`)
  await page.evaluate(() => { document.querySelector("#sheetBody").scrollTop = 0 })
  // save a place
  await page.click("#sClose"); await page.click("#searchBtn"); await page.fill("#q", "vercetti"); await page.waitForTimeout(250)
  await page.locator("#sheetBody [data-place='vercetti-estate']").click(); await page.waitForTimeout(700)
  await page.click("#fav"); await page.waitForTimeout(150)
  check((await page.textContent("#fav")).includes("Saved"), `${theme}: save a place`)
  // recents: the garage search and the place opened from it
  await page.click("#sClose"); await page.click("#searchBtn"); await page.waitForTimeout(300)
  check((await page.locator("[data-q='garage']").count()) === 1 && (await page.locator("#sheetBody [data-place='shore-court-garage']").count()) >= 1, `${theme}: recents keep the search and the place`)
  check((await page.locator("#sheetBody [data-pin]").count()) === 1 && (await page.locator("#sheetBody [data-place='vercetti-estate']").count()) >= 1, `${theme}: Saved lists the pin and the saved place`)
  await shot(page, `phone-recents-${theme}`)
  // spoilers off by default: mission names hidden from search
  await page.click("#sClose"); await page.click("#searchBtn"); await page.fill("#q", "sinfrontera"); await page.waitForTimeout(200)
  check((await page.locator("#sheetBody [data-mission]").count()) === 0, `${theme}: mission names hidden without spoilers`)

  check(errors.length === 0, `${theme}: no console errors`, errors.join(" | "))
  await ctx.close()
}

// a dropped connection: the streets come back by themselves
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ ...devices["iPhone 13"], serviceWorkers: "block" }), page = await ctx.newPage()
  let tries = 0
  await page.route("**/streets.json*", r => ++tries === 1 ? r.abort() : r.continue())
  await page.goto(`${base}/app/`); await page.waitForSelector(".rcard")
  const back = await page.waitForSelector("#streets .highway", { state: "attached", timeout: 9000 }).then(() => true, () => false)
  check(back && tries === 2, "streets: a failed download is tried again", `${tries} tries`)
  await ctx.close()
}

// Spanish follows the browser, search finds both names, and Settings switches it
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ ...devices["iPhone 13"], locale: "es-MX" }), page = await ctx.newPage(), errors = []
  page.on("pageerror", e => errors.push(e.message))
  await page.goto(`${base}/app/`); await page.click("#hintOk"); await page.waitForTimeout(400)
  check(await page.evaluate(() => document.documentElement.lang) === "es" && (await page.textContent("#tabMap")).trim() === "Mapa", "Spanish: follows the browser")
  await page.click("#searchBtn"); await page.waitForTimeout(400)
  for (const q of ["gasolina", "gas station"]) { await page.fill("#q", q); await page.waitForTimeout(250); check((await page.textContent("#sheetBody")).includes("Gasolineras"), `Spanish: "${q}" finds gas stations`) }
  await page.click("#sClose"); await page.evaluate(() => window.flamingo.openPlace("shore-court-garage")); await page.waitForTimeout(900); await shot(page, "phone-spanish")
  await page.evaluate(() => document.querySelector("#tabSettings").click()); await page.waitForTimeout(300); await page.click('[data-lang="en"]'); await page.waitForSelector(".rcard"); await page.waitForTimeout(400)
  check((await page.textContent("#tabMap")).trim() === "Map", "Spanish: Settings switches to English"); check(!errors.length, "Spanish: no errors", errors.join(" | "))
  await ctx.close()
}

// keyboard only: open a card, tick it, and come back to the same pin
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 } }), page = await ctx.newPage()
  await page.addInitScript(() => localStorage["flamingo.v1"] ??= JSON.stringify({ hinted: true }))
  await page.goto(`${base}/app/`); await page.waitForSelector(".rcard"); for (let i = 0; i < 4; i++) await page.keyboard.press("+"); await page.waitForTimeout(900)
  const on = () => page.evaluate(() => { const e = document.activeElement; return { tag: e.tagName, id: e.id, pin: e.dataset?.pin, text: e.getAttribute("aria-label") || e.textContent } })
  let f; for (let i = 0; i < 150 && !(f = await on()).pin; i++) await page.keyboard.press("Tab")
  const pin = f.pin; check(pin, "keyboard: Tab reaches a pin"); await page.waitForTimeout(300); await page.keyboard.press("Enter"); await page.waitForTimeout(600)
  check((await on()).tag === "H2", "keyboard: its card opens at the name"); for (let i = 0; i < 8 && (await on()).id !== "visit"; i++) await page.keyboard.press("Tab")
  await page.keyboard.press("Enter"); await page.waitForTimeout(200); check((await on()).id === "visit", "keyboard: ticking keeps your place")
  await page.keyboard.press("Escape"); await page.waitForTimeout(500); f = await on(); check(f.pin === pin && /visited|hit/i.test(f.text), "keyboard: Esc returns to the pin, now visited", JSON.stringify(f))
  await page.evaluate(() => { const s = JSON.parse(localStorage["flamingo.v1"]); s.contrast = true; localStorage["flamingo.v1"] = JSON.stringify(s) }); await page.reload(); await page.waitForSelector(".rcard")
  check(await page.locator("#map.mono").count() === 1, "black and white pins stay on"); await page.evaluate(() => location.hash = "region/vice-city"); await page.waitForTimeout(1200); await shot(page, "desktop-mono")
  await ctx.close()
}

// a visited place: "Hide found" takes it off the map, with a category chip on too; then export and reset, from Settings
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ ...devices["iPhone 13"] }), page = await ctx.newPage(), errors = []
  page.on("pageerror", e => errors.push(e.message))
  await page.addInitScript(() => localStorage["flamingo.v1"] ??= JSON.stringify({ hinted: true, cluster: false, visited: { "shore-court-garage": 5 }, done: { "m3-02": 6 } }))
  await page.goto(`${base}/app/`); await page.waitForSelector(".rcard"); await page.waitForTimeout(1300)
  await page.evaluate(() => { const f = window.flamingo, s = f.view.s * 5.2; f.setView({ s, x: innerWidth / 2 - 866 * s, y: innerHeight * .42 - 612 * s }) }); await page.waitForTimeout(500)
  const garage = () => page.locator('.pin[data-pin="shore-court-garage"]:not([hidden])').count()
  check((await garage()) === 1, "hide found: a visited place is on the map to start with")
  await page.click(".chip.hide"); await page.waitForTimeout(300)
  check((await garage()) === 0 && (await page.locator(".pin:not([hidden])").count()) > 0, "hide found: it goes, and the rest stay")
  await page.click('.chip[data-c="safehouse"]'); await page.waitForTimeout(900)
  check((await garage()) === 0 && (await page.locator(".pin:not([hidden])").count()) > 0, "hide found: it stays hidden with its category's chip on")
  await page.click(".chip.hide"); await page.waitForTimeout(300)
  check((await garage()) === 1, "hide found: switching off brings it back")

  await page.click("#tabSettings"); await page.waitForTimeout(400)
  const [file] = await Promise.all([page.waitForEvent("download"), page.click("#export")]), sent = JSON.parse(readFileSync(await file.path(), "utf8"))
  check(file.suggestedFilename() === "flamingo-progress.json" && sent.visited["shore-court-garage"] === 5 && sent.done["m3-02"] === 6, "export: the file has your ticks")
  const kept = () => page.evaluate(() => { const s = JSON.parse(localStorage["flamingo.v1"]); return Object.keys(s.visited).length + Object.keys(s.done).length })
  await page.click("#reset"); await page.waitForTimeout(150)
  check((await kept()) === 2, "reset: one tap only asks")
  await page.click("#reset"); await page.waitForTimeout(300)
  check((await kept()) === 0 && (await page.textContent(".stat b")).startsWith("0"), "reset: the second tap clears your ticks")
  check(errors.length === 0, "hide found, export and reset: no errors", errors.join(" | "))
  await ctx.close()
}

// a slow connection: the shops arrive late, after you've moved on
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ ...devices["iPhone 13"], serviceWorkers: "block" }), page = await ctx.newPage()
  await page.addInitScript(() => localStorage.setItem("flamingo.v1", JSON.stringify({ hinted: true, pins: [{ id: "u1", name: "Stash", note: "", x: 640, y: 540, at: 1 }] })))
  await page.route("**/spots.json*", async r => { await new Promise(f => setTimeout(f, 3000)); await r.continue() })
  await page.goto(`${base}/app/#layer/gas`); await page.waitForTimeout(800); await page.click("#tabStory"); await page.waitForTimeout(4000)
  check(!(await page.isVisible("#sheet.open")) && (await page.evaluate(() => location.hash)) === "#story", "slow: shops that load late stay off the Story page")
  await page.goto("about:blank"); await page.goto(`${base}/app/`); await page.waitForTimeout(700); await page.click("#searchBtn"); await page.click('[data-pin="u1"]'); await page.waitForTimeout(300)
  const early = await page.locator("#handy").count(); await page.waitForTimeout(4000)
  check(early === 0 && (await page.locator("#handy .row").count()) === 5, "slow: your pin's closest shops fill in when they load", `${early}`)
  await ctx.close()
}
// desktop: the sheet is a left panel
if (!PART || PART === "rest") {
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2, colorScheme: "light" })
  const page = await ctx.newPage(), errors = []
  page.on("pageerror", e => errors.push(e.message))
  await page.addInitScript(() => localStorage.setItem("flamingo.v1", JSON.stringify({ hinted: true })))
  await page.goto(`${base}/app/#region/vice-city`); await page.waitForSelector(".rcard"); await page.waitForTimeout(1400)
  const box = await page.locator("#sheet").boundingBox()
  check(box && box.x < 40 && box.width < 420, "desktop: sheet is a left panel", JSON.stringify(box))
  const head = await page.locator("#sheetBody .ph").boundingBox()
  check(head.y - box.y >= 14, "desktop: a card has room above its title", `${head.y - box.y}px`)
  await shot(page, "desktop-region-light")
  await page.click("#sClose"); await page.click("#fit"); await page.waitForTimeout(700)
  await shot(page, "desktop-map-light")
  // beside the map, the matches come into view once you stop typing
  const whole = await page.evaluate(() => window.flamingo.view.s); await page.evaluate(() => location.hash = "search"); await page.waitForSelector("#q"); await page.fill("#q", "ambrosia"); await page.waitForTimeout(1500)
  const seen = await page.evaluate(() => [...document.querySelectorAll(".pin.lettered:not([hidden]), .cluster:not([hidden])")].map(e => e.getBoundingClientRect()).filter(r => r.left > 410 && r.right < innerWidth && r.top > 0 && r.bottom < innerHeight).length)
  const zoom = await page.evaluate(() => window.flamingo.view.s)
  check(seen > 1 && zoom > whole * 1.5, "desktop: search moves the map to its matches", `${seen} in view, ${(zoom / whole).toFixed(1)} times closer`)
  await shot(page, "desktop-search-light")
  await page.emulateMedia({ colorScheme: "dark" }); await page.goto(`${base}/app/#region/vice-city`); await page.waitForTimeout(1400)
  await shot(page, "desktop-region-dark")
  await page.click("#sClose"); await page.click("#fit"); await page.waitForTimeout(700)
  await shot(page, "desktop-map-dark")
  check(errors.length === 0, "desktop: no console errors", errors.join(" | "))
  await ctx.close()
}
await browser.close()
// the landing page shows these exact screenshots
if (!fails && out === "docs/img/qa") {
  const { copyFileSync, existsSync } = await import("node:fs")   // run missions.mjs and planner.mjs first: some are theirs
  for (const n of ["phone-search", "phone-vicecity", "phone-place", "phone-browse", "phone-settings", "phone-story", "phone-checklist", "phone-layers", "phone-searchmap", "phone-mypin", "phone-recents", "phone-handy", "phone-shops", "phone-gas", "phone-todo", "phone-mission", "phone-run", "phone-report", "phone-hundred", "phone-plan", "desktop-region"]) for (const t of ["light", "dark"]) if (existsSync(`${out}/${n}-${t}.png`)) copyFileSync(`${out}/${n}-${t}.png`, `web/img/${n}-${t}.png`)
  console.log("landing screenshots updated in web/img")
}
console.log(fails ? `${fails} FAILED` : "ALL PASS")
process.exit(fails ? 1 : 0)
