// QuickNotes API: a tiny notes service used to practise DevOps.
//
// Endpoints
//   GET  /health      -> is the app alive? (used by Docker, Kubernetes, monitoring)
//   GET  /api/notes   -> list all notes
//   POST /api/notes   -> add a note: {"text": "..."}
//   GET  /metrics     -> numbers for Prometheus
//
// All settings come from environment variables, never from the code.
const express = require("express");
const { Pool } = require("pg");
const client = require("prom-client");

// ---- Metrics (Prometheus reads these from /metrics) ----
const requests = new client.Counter({
  name: "http_requests_total",
  help: "Total HTTP requests",
  labelNames: ["method", "path", "status"],
});
const latency = new client.Histogram({
  name: "http_request_seconds",
  help: "Request duration in seconds",
  labelNames: ["path"],
});
client.collectDefaultMetrics(); // memory, CPU and more, for free

// ---- Database settings, read from environment variables ----
const pool = new Pool({
  host: process.env.DB_HOST || "localhost",
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || "quicknotes",
  user: process.env.DB_USER || "quicknotes",
  password: process.env.DB_PASSWORD || "",
  // "disable" for local Docker Compose, "require" for Azure
  ssl: process.env.DB_SSLMODE === "require" ? { rejectUnauthorized: true } : false,
  connectionTimeoutMillis: 5000,
});

// Create the notes table the first time we need the database
let tableReady = null;
function db() {
  if (!tableReady) {
    tableReady = pool
      .query(
        "CREATE TABLE IF NOT EXISTS notes (" +
          " id SERIAL PRIMARY KEY," +
          " text TEXT NOT NULL," +
          " created_at TIMESTAMPTZ NOT NULL DEFAULT now())"
      )
      .catch((err) => {
        tableReady = null; // try again next time
        throw err;
      });
  }
  return tableReady.then(() => pool);
}

const app = express();
app.use(express.json());

// Time every request and count it (except /metrics itself)
app.use((req, res, next) => {
  const stop = latency.startTimer();
  res.on("finish", () => {
    if (req.path !== "/metrics") {
      stop({ path: req.path });
      requests.inc({ method: req.method, path: req.path, status: res.statusCode });
    }
  });
  next();
});

app.get("/health", (req, res) => {
  // Kept simple on purpose: it answers even if the database is down,
  // so Kubernetes doesn't restart the app just because the DB is slow.
  res.json({ status: "ok" });
});

app.get("/api/notes", async (req, res, next) => {
  try {
    const conn = await db();
    const result = await conn.query("SELECT id, text, created_at FROM notes ORDER BY id DESC");
    res.json(result.rows);
  } catch (err) {
    next(err);
  }
});

app.post("/api/notes", async (req, res, next) => {
  const text = String((req.body && req.body.text) || "").trim();
  if (!text) {
    return res.status(400).json({ error: "text is required" });
  }
  if (text.length > 500) {
    return res.status(400).json({ error: "text must be 500 characters or fewer" });
  }
  try {
    const conn = await db();
    const result = await conn.query(
      "INSERT INTO notes (text) VALUES ($1) RETURNING id, text, created_at",
      [text]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) {
    next(err);
  }
});

app.get("/metrics", async (req, res) => {
  res.set("Content-Type", client.register.contentType);
  res.send(await client.register.metrics());
});

// Any error (for example, the database is down) -> 500 and a log line
app.use((err, req, res, next) => {
  console.error(err);
  res.status(500).json({ error: "something went wrong" });
});

module.exports = { app, pool };
