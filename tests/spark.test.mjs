// spark.js is the sign-in and data client the site uses. Storage is an in-memory map and fetch is stubbed, so nothing leaves the test.
import { test } from "node:test"
import assert from "node:assert/strict"
import { createClient } from "../web/app/spark.js"

const API = "https://api.test"
const KEY = "sb-spark-auth-token"
const FUTURE = 4102444800, PAST = 1000
const jwt = exp => `h.${Buffer.from(JSON.stringify({ exp })).toString("base64")}.s`
const session = (exp = FUTURE) => ({ access_token: jwt(exp), refresh_token: "r1", user: { id: "u1" } })
const memory = initial => {
  const m = new Map(initial ? [[KEY, JSON.stringify(initial)]] : [])
  return { getItem: k => m.get(k) ?? null, setItem: (k, v) => m.set(k, v), removeItem: k => m.delete(k) }
}
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } })
function network(t, reply) {
  const calls = []
  t.mock.method(globalThis, "fetch", async (url, init = {}) => {
    calls.push({ url: String(url), method: init.method || "GET", headers: init.headers || {} })
    return reply(String(url), init)
  })
  return calls
}

test("a saved session is read back without a network call", async t => {
  const calls = network(t, () => json({}))
  const sb = createClient(API, "anon", { storage: memory(session()) })
  const { data, error } = await sb.auth.getSession()
  assert.equal(error, null)
  assert.equal(data.session.user.id, "u1")
  assert.equal(calls.length, 0)
})

test("signing in stores the session and tells listeners", async t => {
  network(t, url => (url.includes("grant_type=password") ? json(session()) : json({})))
  const store = memory()
  const sb = createClient(API, "anon", { storage: store })
  const events = []
  sb.auth.onAuthStateChange(e => events.push(e))
  const r = await sb.auth.signInWithPassword({ email: "a@b.c", password: "pw" })
  assert.equal(r.error, null)
  assert.equal(r.data.user.id, "u1")
  assert.ok(store.getItem(KEY))
  assert.ok(events.includes("SIGNED_IN"), events.join())
})

test("a failed sign-in gives the server's message and stores nothing", async t => {
  network(t, () => json({ error: "invalid login" }, 400))
  const store = memory()
  const sb = createClient(API, "anon", { storage: store })
  const r = await sb.auth.signInWithPassword({ email: "a@b.c", password: "wrong" })
  assert.equal(r.data, null)
  assert.equal(r.error.message, "invalid login")
  assert.equal(r.error.status, 400)
  assert.equal(store.getItem(KEY), null)
})

test("queries become PostgREST filters, with the token attached", async t => {
  const calls = network(t, () => json([{ id: "a" }]))
  const sb = createClient(API, "anon", { storage: memory(session()) })
  const { data, error } = await sb.from("progress").select("id, name").eq("visited", true).order("id", { ascending: false }).limit(5)
  assert.equal(error, null)
  assert.deepEqual(data, [{ id: "a" }])
  const u = new URL(calls[0].url)
  assert.equal(u.pathname, "/rest/progress")
  assert.equal(u.searchParams.get("select"), "id,name")
  assert.equal(u.searchParams.get("visited"), "eq.true")
  assert.equal(u.searchParams.get("order"), "id.desc")
  assert.equal(u.searchParams.get("limit"), "5")
  assert.equal(calls[0].headers.Authorization, `Bearer ${session().access_token}`)
})

test("an expired session that the server refuses to refresh signs out", async t => {
  const calls = network(t, url => (url.includes("grant_type=refresh_token") ? json({ error: "bad refresh" }, 401) : json([])))
  const store = memory(session(PAST))
  const sb = createClient(API, "anon", { storage: store })
  const { data } = await sb.auth.getSession()
  assert.equal(data.session, null)
  assert.equal(store.getItem(KEY), null)
  assert.equal(calls.length, 1)
})

test("an expired session stays signed in while offline", async t => {
  network(t, async () => { throw new TypeError("fetch failed") })
  const store = memory(session(PAST))
  const sb = createClient(API, "anon", { storage: store })
  const { data } = await sb.auth.getSession()
  assert.equal(data.session.user.id, "u1")
  assert.ok(store.getItem(KEY))
})

test("signing out tells the server and clears the session", async t => {
  const calls = network(t, () => json({}))
  const store = memory(session())
  const sb = createClient(API, "anon", { storage: store })
  const r = await sb.auth.signOut()
  assert.equal(r.error, null)
  assert.equal(store.getItem(KEY), null)
  assert.equal(calls.length, 1)
  assert.match(calls[0].url, /\/auth\/logout$/)
})
