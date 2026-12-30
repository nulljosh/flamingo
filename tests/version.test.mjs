// The site, the iPhone app, its widget and the Mac app are one version. The App Store turns away a widget that doesn't match its app.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
const read = f => readFileSync(new URL(`../${f}`, import.meta.url), "utf8")

test("every app has the site's version, and one build number", () => {
  const site = read("web/app/app.js").match(/VERSION = "([^"]+)"/)[1], yml = read("apple/project.yml")
  const all = k => [...yml.matchAll(new RegExp(`${k}: "([^"]+)"`, "g"))].map(m => m[1])
  assert.deepEqual(all("MARKETING_VERSION"), [site, site, site, site])
  const builds = all("CURRENT_PROJECT_VERSION")
  assert.equal(builds.length, 4); assert.equal(new Set(builds).size, 1)
})
