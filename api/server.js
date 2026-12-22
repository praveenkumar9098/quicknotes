// Starts the API. Kept apart from app.js so the tests can use the app without a server.
const { app, pool } = require("./app");

const port = Number(process.env.PORT || 8000);
const server = app.listen(port, "0.0.0.0", () => {
  console.log(`QuickNotes API listening on port ${port}`);
});

// Kubernetes sends SIGTERM before stopping a pod: finish requests, then exit
process.on("SIGTERM", () => {
  console.log("SIGTERM received, shutting down");
  server.close(() => pool.end().then(() => process.exit(0)));
});
