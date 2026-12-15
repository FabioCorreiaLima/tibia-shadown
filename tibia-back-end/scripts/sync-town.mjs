// Copies the town's walls from the Godot project into src/realtime/town-map.ts,
// so the server checks the same walls the game draws. Run after editing the town:
//   npm run sync:town
import { readFileSync, writeFileSync } from "node:fs";

const source = new URL("../../world/town/data/hub_layout.json", import.meta.url);
const target = new URL("../src/realtime/town-map.ts", import.meta.url);
const layout = JSON.parse(readFileSync(source, "utf8"));
const file = readFileSync(target, "utf8");
const start = file.indexOf("export const TOWN_LAYOUT = {");
const end = file.indexOf("};", start) + 2;
if (start < 0 || end < 2) throw new Error("TOWN_LAYOUT not found in town-map.ts");
const walls = layout.walls.map((w) => `    [${w.join(", ")}],`).join("\n");
const block = `export const TOWN_LAYOUT = {
  size: [${layout.size.join(", ")}] as const,
  spawn: [${layout.spawn.join(", ")}] as const,
  /** Each wall is [left, top, width, height], as hub_world.gd reads them. */
  walls: [
${walls}
  ] as ReadonlyArray<readonly [number, number, number, number]>,
};`;
writeFileSync(target, file.slice(0, start) + block + file.slice(end));
console.log(`town-map.ts: ${layout.walls.length} walls`);
