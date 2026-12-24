/**
 * Runs the real API on in-memory repositories, with no database. Used to
 * test the Godot client end to end:  npx tsx tests/e2e/memory-server.ts 3456
 * The item catalog is the game's own bundled file, so buying, equipping and
 * loot work as they do against the real database.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { buildTestApp } from "../helpers.js";
import { InMemoryContentRepository } from "../../src/modules/content/content.memory-repository.js";
import { UNLOCK_RULES } from "../../src/modules/players/unlock-rules.js";
import { GOLD_RULES } from "../../src/modules/gold/gold.service.js";

// The game's network test hunts offline and duels right after signing up.
const port = Number(process.argv[2] ?? 3456);
const bundled = JSON.parse(readFileSync(fileURLToPath(new URL("../../../items/data/items.json", import.meta.url)), "utf8"));
const content = new InMemoryContentRepository({
  version: 1,
  items: Object.entries(bundled.items ?? {}) as never,
  merchants: Object.entries(bundled.merchants ?? {}) as never,
});
const test = await buildTestApp({ content, startLevel: UNLOCK_RULES.offlineHunt });
const { app } = test;
// New characters start with gold, as createStarterRows does in the database.
test.playerRepo.onStarterRows = (id) => test.goldRepo.grant(id, GOLD_RULES.starter, "starter", "new-character");
await app.listen({ port, host: "127.0.0.1" });
console.log(`memory API on ${port}`);
