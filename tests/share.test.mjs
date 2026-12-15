// Links that carry a run or a mission: no two stops share a code, and a bad link does nothing.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { code, encodeRun, decodeRun, encodeMission, decodeMission, reportMail, MAX_STOPS } from "../web/app/share.js"

const json = p => JSON.parse(readFileSync(new URL(p, import.meta.url)))
const d = json("../web/data/leonida.json"), ids = [...new Set([...d.places.map(p => p.id), ...["items", "spots"].flatMap(f => json(`../web/data/${f}.json`).sets.flatMap(s => s.items.map(i => i[0])))])]

test("every pin has a code of its own, and codes never change", () => {
  assert.equal(new Set(ids.map(code)).size, ids.length)
  // links people have already sent depend on these; apple/Tests checks the same ones
  assert.deepEqual(["shore-court-garage", "fl:003", "lake-leonida"].map(code), ["TaQGS","mq6y_","NmZ-R"])
})
test("a run comes back as it was sent", () => {
  const run = ["shore-court-garage", "lake-leonida", "ocean-beach"]
  assert.deepEqual(decodeRun(encodeRun(run), ids), { ids: run, lost: 0 })
  assert.deepEqual(decodeRun(encodeRun([...run, "gone-from-the-map", run[0]]), ids), { ids: run, lost: 1 })
  assert.equal(encodeRun(ids).length, MAX_STOPS * 5)
})
test("a bad run link does nothing", () => {
  for (const bad of [undefined, "", "abc", "<img>", "AAAAA", "%%%%%", "A".repeat(5 * MAX_STOPS + 5), "../..", "AAAAA BBBB"]) assert.equal(decodeRun(bad, ids), null, String(bad))
})
test("a mission is checked and cut to size", () => {
  const p = { x: 640.25, y: 540, name: "Stash / spot #1", note: "Under the <b>tower</b>\n50% off", from: "Jo/Ann" }
  assert.deepEqual(decodeMission(encodeMission(p), d.size), { x: 640.3, y: 540, name: p.name, note: "Under the <b>tower</b> 50% off", from: "Jo/Ann" })
  assert.deepEqual(decodeMission(encodeMission({ x: 1, y: 2, name: "A", note: "", from: "" }), d.size), { x: 1, y: 2, name: "A", note: "", from: "" })
  assert.equal(encodeMission({ x: 1, y: 2, name: "A", note: "", from: "" }), "10/20/A")
  assert.equal(encodeMission(p), "6403/5400/Stash%20%2F%20spot%20%231/Under%20the%20%3Cb%3Etower%3C%2Fb%3E%2050%25%20off/Jo%2FAnn")   // apple/Tests checks the same one
  assert.equal(encodeMission({ x: 1, y: 2, name: "A", from: "Jo" }), "10/20/A//Jo")
  for (const bad of ["", "1", "-5/10/x", "1e9/5/x", "99999999/1/x", "999999/10/x", "10/10/%E0%A4%A", "a/b/c"]) assert.equal(decodeMission(bad, d.size), null, bad)
  assert.equal(decodeMission(`10/10/${"x".repeat(5000)}`, d.size).name.length, 60)
  assert.equal(decodeMission("10/10/a%E2%80%AEb", d.size).name, "a b")
})
test("a report says which pin, where it is and where it should be", () => {
  const url = reportMail({ id: "x-1", name: "Tom & Jerry's", x: 1, y: 2 }, { what: "Wrong place", to: { x: 3, y: 4 }, metres: 40, version: "9.0.0", note: "it's next door & down" })
  const q = new URL(url).searchParams
  assert.equal(q.get("subject"), "Wrong pin: Tom & Jerry's")
  assert.equal(q.get("body"), "Pin: Tom & Jerry's (x-1)\nProblem: Wrong place\nNow: 1.0, 2.0\nShould be: 3.0, 4.0 (40 m away)\nFlamingo 9.0.0\n\nit's next door & down\n")
})
