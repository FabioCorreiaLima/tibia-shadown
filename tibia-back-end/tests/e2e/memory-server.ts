/**
 * Runs the real API on in-memory repositories, with no database. Used to
 * test the Godot client end to end:  npx tsx tests/e2e/memory-server.ts 3456
 */
import { buildTestApp } from "../helpers.js";

const port = Number(process.argv[2] ?? 3456);
const { app } = await buildTestApp();
await app.listen({ port, host: "127.0.0.1" });
console.log(`memory API on ${port}`);
