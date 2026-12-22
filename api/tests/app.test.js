// Unit tests. They don't need a database: they test the parts that run before it.
// Run with: npm test
const { test, before, after } = require("node:test");
const assert = require("node:assert");
const { app, pool } = require("../app");

let server;
let base;

before(() => {
  server = app.listen(0); // 0 = any free port
  base = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  server.close();
  await pool.end();
});

test("health says ok", async () => {
  const res = await fetch(`${base}/health`);
  assert.strictEqual(res.status, 200);
  assert.deepStrictEqual(await res.json(), { status: "ok" });
});

test("empty note is rejected", async () => {
  const res = await fetch(`${base}/api/notes`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ text: "   " }),
  });
  assert.strictEqual(res.status, 400);
});

test("too long note is rejected", async () => {
  const res = await fetch(`${base}/api/notes`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ text: "x".repeat(501) }),
  });
  assert.strictEqual(res.status, 400);
});

test("metrics page works", async () => {
  await fetch(`${base}/health`);
  const res = await fetch(`${base}/metrics`);
  assert.strictEqual(res.status, 200);
  assert.match(await res.text(), /http_requests_total/);
});
