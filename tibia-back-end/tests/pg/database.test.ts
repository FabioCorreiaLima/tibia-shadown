import { randomUUID } from "node:crypto";
import type { FastifyInstance } from "fastify";
import { readdir, readFile } from "node:fs/promises";
import { join } from "node:path";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadEnv } from "../../src/config/env.js";
import { createServices, type AppServices } from "../../src/container.js";
import { applyMigrations } from "../../src/database/migrations.js";
import { createPool, type Database } from "../../src/database/pool.js";
import { PgContentRepository } from "../../src/modules/content/content.pg-repository.js";
import { PgFeedbackRepository } from "../../src/modules/feedback/feedback.pg-repository.js";
import { GEM_RULES } from "../../src/modules/gems/gem.service.js";
import { PgGoldRepository } from "../../src/modules/gold/gold.pg-repository.js";
import { PgUnitOfWork } from "../../src/database/unit-of-work.js";
import { pgRepositories } from "../../src/repositories.js";
import { DjangoPasswordHasher } from "../../src/shared/security/django-password.js";
import { FakePayments } from "../fake-payments.js";
import { MemoryMailer } from "../../src/shared/mail/mailer.js";
import { brokenByHostileInputs } from "../hostile-inputs.js";
import { MIGRATIONS, siteSchemaSql } from "./site-schema.js";

/**
 * The migrations and every PostgreSQL repository against a real database. Runs
 * when TEST_DATABASE_URL names a server where databases can be created (the CI
 * has one); each run makes its own database and removes it at the end.
 */
const SERVER = process.env.TEST_DATABASE_URL;

describe.skipIf(!SERVER)("with a real database", () => {
  const name = `game_test_${randomUUID().replaceAll("-", "")}`;
  const mailer = new MemoryMailer();
  const payments = new FakePayments();
  let admin: Database;
  let db: Database;
  let app: FastifyInstance;
  let services: AppServices;
  let people = 0;

  beforeAll(async () => {
    admin = createPool(SERVER!);
    await admin.query(`create database ${name}`);
    const url = new URL(SERVER!);
    url.pathname = `/${name}`;
    db = createPool(url.href);
    await db.query(await siteSchemaSql());
    await db.query("insert into home_server (name, creation_date, status, energy_to_revive, record_players_online) values ('Shadown', now(), 'online', 0, 0)");
    // Two servers starting at once: each file is applied by only one of them.
    const applied = await Promise.all([applyMigrations(db, MIGRATIONS), applyMigrations(db, MIGRATIONS)]);
    expect(new Set(applied.flat()).size).toBe(applied.flat().length);
    expect(applied.flat().length).toBeGreaterThan(30);
    const env = loadEnv({ NODE_ENV: "test", DATABASE_URL: url.href, JWT_SECRET: "a-secret-only-for-tests-0123456789abcdef", AUTH_RATE_LIMIT: "1000", ACCOUNTS_PER_ADDRESS: "1000" });
    services = createServices(pgRepositories(db), { uow: new PgUnitOfWork(db), hasher: new DjangoPasswordHasher(), mailer, payments });
    app = await buildApp({ env, db, services });
  }, 60_000);

  afterAll(async () => {
    await app?.close();
    await db?.end();
    await admin?.query(`drop database if exists ${name}`);
    await admin?.end();
  });

  async function call(token: string, method: "GET" | "POST" | "PUT" | "PATCH" | "DELETE", url: string, payload?: object) {
    const res = await app.inject({ method, url, headers: { authorization: `Bearer ${token}` }, payload });
    return { status: res.statusCode, body: res.json() };
  }

  async function newPlayer(vocation = "Knight", level = 30) {
    const email = `p${++people}@example.com`;
    // Names have only letters: "aa", "ab"... are enough for 676 players.
    const letters = [Math.floor(people / 26), people % 26].map((n) => String.fromCharCode(97 + n)).join("");
    const res = await app.inject({
      method: "POST", url: "/auth/register",
      payload: { email, password: "senha123", character: { name: `Heroi ${letters}`, vocation } },
    });
    expect(res.body).toContain("token");
    const { token, player } = res.json();
    // Old enough for everything that opens with the level.
    await db.query("update home_player set level = $2 where id = $1", [player.id, level]);
    return { email, token: token as string, id: player.id as number };
  }

  const setGold = (id: number, gold: number) => db.query("update home_player set balance = $2 where id = $1", [id, gold]);
  /** After the welcome gems, which come on the first look at the wallet. */
  const setGems = async (id: number, gems: number) => {
    await services.gems.ensureWelcome(id);
    await db.query("update home_account set coins = $2 where id = (select account_id from home_player where id = $1)", [id, gems]);
  };
  const statuses = (all: { status: number }[]) => all.map((r) => r.status).sort();

  it("counts sign-ups that arrive together from one network", async () => {
    const origin = { address: "203.0.113.9", mostAccounts: 2 };
    const tries = await Promise.allSettled([1, 2, 3, 4, 5].map((n) =>
      services.auth.register({ email: `clone${n}@example.com`, password: "senha123", name: "Clone" }, origin)));
    expect(tries.filter((r) => r.status === "fulfilled")).toHaveLength(2);
  });

  it("answers wrong values in every route without breaking", async () => {
    const { token, id } = await newPlayer();
    expect(await brokenByHostileInputs(app, token, id)).toEqual([]);
  }, 60_000);

  it("has nothing left to apply after the first time", async () => {
    expect(await applyMigrations(db, MIGRATIONS)).toEqual([]);
  });

  it("answers every page a character reads", async () => {
    const p = await newPlayer();
    const mine = ["", "/daily-tasks", "/enchantments", "/wear", "/forge", "/outfits", "/items", "/gold", "/gems", "/state", "/duels",
      "/ranking", "/market", "/guild", "/stages", "/stages/danger", "/daily-boss", "/loyalty", "/training", "/stamina", "/bank", "/roulette", "/town"].map((path) => `/players/${p.id}${path}`);
    const shared = ["/auth/me", "/players", "/content", "/content/version", "/vocations",
      "/servers", "/guilds", "/market", "/ranking", "/duels", "/events", "/daily-creature", "/stages", "/stages/drops", "/stages/dark_forest/info",
      "/health", "/health/database"];
    for (const url of [...mine, ...shared]) {
      const res = await call(p.token, "GET", url);
      expect(`${url} ${res.status}`).toBe(`${url} 200`);
    }
  });

  it("keeps the player's feedback with the e-mail of the account", async () => {
    const p = await newPlayer();
    const sent = await call(p.token, "POST", `/players/${p.id}/feedback`, { kind: "suggestion", message: "Mais fases de gelo" });
    expect(sent.status).toBe(201);
    const { rows } = await db.query("select feedback_type, message, email from home_feedback where player_id = $1", [p.id]);
    expect(rows).toEqual([{ feedback_type: "suggestion", message: "Mais fases de gelo", email: p.email }]);
    expect(await new PgFeedbackRepository(db).countSince(p.id, new Date(Date.now() - 60_000))).toBe(1);
  });

  it("bans an account with its network and lets it back", async () => {
    const [gm, p] = [await newPlayer(), await newPlayer()];
    await db.query("update home_account set account_type = 4 where id = (select account_id from home_player where id = $1)", [gm.id]);
    await call(p.token, "GET", "/players");
    const { rows: [target] } = await db.query(
      "select u.id, p.name, u.last_address from home_customuser u join home_account a on a.user_id = u.id join home_player p on p.account_id = a.id where p.id = $1", [p.id]);
    expect(target.last_address).toBe("127.0.0.1");
    // Everyone in these tests comes from the same address: another one for the player.
    await db.query("update home_customuser set last_address = '9.9.9.9' where id = $1", [target.id]);
    const order = { character: String(target.name).toUpperCase(), days: 90, reason: "Trapaça", closeAddress: true };
    expect((await call(gm.token, "POST", "/gm/bans", order)).status).toBe(201);
    expect((await call(p.token, "GET", "/players")).body.error).toBe("BANNED");
    expect(await services.bans.assertOpen("9.9.9.9").catch((err) => err.code)).toBe("ADDRESS_BANNED");
    const { items } = (await call(gm.token, "GET", "/gm/bans")).body;
    expect(items).toMatchObject([{ userId: target.id, characters: [target.name], reason: "Trapaça" }]);
    expect(Date.parse(items[0].addressUntil)).toBeLessThan(Date.parse(items[0].until));
    expect((await call(gm.token, "DELETE", `/gm/bans/${target.id}`)).status).toBe(200);
    expect((await call(p.token, "GET", "/players")).status).toBe(200);
    await services.bans.assertOpen("9.9.9.9");
  });

  it("has a source for every item: a shop, a monster or a boss", async () => {
    const p = await newPlayer();
    const { items, merchants } = (await call(p.token, "GET", "/content")).body;
    const { stages } = (await call(p.token, "GET", "/stages/drops")).body;
    const sources = new Set<string>([
      ...Object.values(merchants as Record<string, { items: string[] }>).flatMap((m) => m.items),
      ...stages.flatMap((s: { monsters: { items: string[] }[]; boss: string[] }) => [...s.boss, ...s.monsters.flatMap((m) => m.items)]),
    ]);
    expect(Object.keys(items).length).toBeGreaterThan(300);
    expect(Object.keys(items).filter((id) => !sources.has(id))).toEqual([]);
    expect([...sources].filter((id) => !items[id])).toEqual([]);
  });

  it("knows exactly the monsters the game puts in a stage, with something to drop there", async () => {
    const p = await newPlayer();
    const profiles = join(import.meta.dirname, "../../../world/stages/profiles");
    const files = (await readdir(profiles)).filter((f) => f.endsWith(".tres"));
    expect(files.length).toBeGreaterThan(20);
    const missing: string[] = [];
    const extra: string[] = [];
    for (const file of files) {
      const stage = file.replace(".tres", "");
      const text = await readFile(join(profiles, file), "utf8");
      const ids = [...text.match(/enemy_profile_ids = PackedStringArray\((.*)\)/)![1]!.matchAll(/"(\w+)"/g)].map((m) => m[1]!);
      const { creatures } = (await call(p.token, "GET", `/stages/${stage}/info`)).body.loot.monsters;
      const withItems = new Set((creatures as { key: string; items: unknown[] }[]).filter((c) => c.items.length > 0).map((c) => c.key));
      missing.push(...ids.filter((id) => !withItems.has(id)).map((id) => `${stage}/${id}`));
      extra.push(...(creatures as { key: string }[]).filter((c) => !ids.includes(c.key)).map((c) => `${stage}/${c.key}`));
    }
    expect(missing).toEqual([]);
    expect(extra).toEqual([]);
  });

  it("answers that a text with a zero byte is invalid", async () => {
    const p = await newPlayer();
    expect((await call(p.token, "GET", "/guilds?search=%00")).status).toBe(400);
  });

  it("keeps gold in the bank with its interest, and opens a chest", async () => {
    const p = await newPlayer();
    await setGold(p.id, 5000);
    const url = (path: string) => `/players/${p.id}/${path}`;
    expect((await call(p.token, "POST", url("bank/deposit"), { amount: 3000 })).body).toMatchObject({ bank: 3000, gold: 2000 });
    await db.query("update home_player set bank_interest_day = bank_interest_day - 1 where id = $1", [p.id]);
    // Asked twice at once, the day is still paid once.
    await Promise.all([1, 2, 3].map(() => call(p.token, "GET", url("bank"))));
    expect((await call(p.token, "GET", url("bank"))).body).toMatchObject({ bank: 3030, interest: 0 });
    const all = await Promise.all([1, 2].map(() => call(p.token, "POST", url("bank/withdraw"), { amount: 3030 })));
    expect(statuses(all)).toEqual([200, 422]);

    await services.playerItems!.give(p.id, [{ id: "chave_de_prata", qty: 1 }, { id: "chave_de_platina", qty: 1 }]);
    const opened = await Promise.all([1, 2].map(() => call(p.token, "POST", url("chests/open"), { chest: "silver" })));
    expect(statuses(opened)).toEqual([200, 422]);
    const { found, gold, items } = opened.find((r) => r.status === 200)!.body;
    expect(gold).toBe(5030 + found.gold);
    expect(items.bag.some((s: { id: string }) => s.id === found.item)).toBe(true);
    expect(items.bag.some((s: { id: string }) => s.id === "chave_de_prata")).toBe(false);
    expect((await call(p.token, "POST", url("chests/open"), { chest: "platinum" })).status).toBe(200);
  });

  it("locks, dismantles and forges on the site's own tables", async () => {
    const p = await newPlayer();
    const url = (path: string) => `/players/${p.id}/${path}`;
    const count = async (sql: string) => (await db.query<{ n: number }>(`select count(*)::int as n from ${sql} where player_id = $1`, [p.id])).rows[0]!.n;
    let bag = (await call(p.token, "GET", url("items"))).body.bag as { id: string; locked?: boolean }[];
    const at = (id: string) => bag.findIndex((s) => s.id === id);
    await call(p.token, "POST", url("items/lock"), { index: at("escudo_basico"), locked: true });
    await call(p.token, "POST", url("items/lock"), { slot: "weapon", locked: true });
    // Both marks stay when the rows are written again.
    const moved = (await call(p.token, "POST", url("items/move"), { from: at("escudo_basico"), to: 0 })).body;
    expect(moved.bag[0]).toEqual({ id: "escudo_basico", qty: 1, locked: true });
    expect(moved.equipment_locked).toEqual(["weapon"]);
    expect(await count("home_favoriteinventoryitem")).toBe(1);
    expect(await count("home_favoriteequipmentitem")).toBe(1);
    expect((await call(p.token, "POST", url("forge/dismantle"), { index: 0, item: "escudo_basico", quantity: 1 })).body.error).toBe("ITEM_LOCKED");

    bag = moved.bag;
    const arrows = await call(p.token, "POST", url("forge/dismantle"), { index: at("flecha_basica"), item: "flecha_basica", quantity: 10 });
    expect(arrows.body).toMatchObject({ gained: 50, dust: 50 });
    expect((await db.query("select item_name, quantity from home_itemdestroylog where player_id = $1", [p.id])).rows).toEqual([{ item_name: "Flecha Básica", quantity: 10 }]);
    expect((await call(p.token, "POST", url("forge"), { item: "espada_basica" })).body).toMatchObject({ success: true, spentDust: 20, dust: 30 });
    expect((await call(p.token, "GET", url("forge"))).body.dust).toBe(30);
    // At +10 it can gain a rarity.
    await db.query("update home_forge_upgrade set tier = 10 where player_id = $1", [p.id]);
    await db.query("update home_player set dust = 330, balance = 5000 where id = $1", [p.id]);
    const raised = (await call(p.token, "POST", url("forge/rarity"), { item: "espada_basica" })).body;
    expect(raised).toMatchObject({ rarity: "uncommon", quality: { rarity: "uncommon" }, dust: 30, gold: 3000 });
    expect((await call(p.token, "GET", url("forge"))).body.upgrades).toEqual([{ itemKey: "espada_basica", tier: 10 }]);
    // The piece keeps it in its row, through every place it goes to.
    expect((await call(p.token, "GET", url("items"))).body.equipment_quality).toEqual({ weapon: raised.quality });
    await call(p.token, "POST", url("items/lock"), { slot: "weapon", locked: false });
    const off = (await call(p.token, "POST", url("items/unequip"), { slot: "weapon" })).body.bag;
    expect(off.at(-1)).toEqual({ id: "espada_basica", qty: 1, quality: raised.quality });
    const sale = (await call(p.token, "POST", url("market"), { item: "espada_basica", quantity: 1, price: 10, currency: "gold", index: off.length - 1 })).body;
    expect(sale.listing.quality).toEqual(raised.quality);
    const listed = (await call(p.token, "GET", "/market?search=Espada")).body.items.find((l: { id: number }) => l.id === sale.listing.id);
    // The same offer by kind and vocation, counted too; and not among the wands.
    const swords = (await call(p.token, "GET", "/market?type=sword&vocation=knight")).body;
    expect(swords.items.map((l: { id: number }) => l.id)).toContain(sale.listing.id);
    expect(swords.total).toBe(swords.items.length);
    expect((await call(p.token, "GET", "/market?type=wand")).body.items).toEqual([]);
    expect(listed.quality).toEqual(raised.quality);
    const back = (await call(p.token, "POST", url(`market/${sale.listing.id}/cancel`))).body.items.bag;
    expect(back.at(-1).quality).toEqual(raised.quality);

    // Five taps at once destroy it once.
    const twice = await Promise.all([1, 2, 3, 4, 5].map(() =>
      call(p.token, "POST", url("forge/dismantle"), { index: at("capacete_basico"), item: "capacete_basico", quantity: 1 })));
    expect(twice.filter((r) => r.status === 200)).toHaveLength(1);
    expect((await call(p.token, "GET", url("forge"))).body.dust).toBe(35);
  });

  it("counts the spins of the roulette, even two at once", async () => {
    const p = await newPlayer();
    await setGold(p.id, 100_000);
    const spin = () => call(p.token, "POST", `/players/${p.id}/roulette/spin`, { wheel: "simple" });
    const spins = await Promise.all(Array.from({ length: 12 }, spin));
    expect(spins.filter((s) => s.status === 200).length).toBe(10);
    expect(spins.filter((s) => s.body.error === "NO_SPINS_LEFT").length).toBe(2);
    const paid = await db.query("select count(*)::int as n from home_gold_ledger where player_id = $1 and currency = 'gold' and reason = 'roulette'", [p.id]);
    expect(paid.rows[0].n).toBe(10);
    expect((await call(p.token, "GET", `/players/${p.id}/roulette`)).body.spinsLeft).toBe(0);
  });

  it("keeps a device signed in, at most five of them, until it signs out", async () => {
    const p = await newPlayer();
    const post = async (path: string, payload: object) => {
      const res = await app.inject({ method: "POST", url: `/auth/${path}`, payload });
      return { status: res.statusCode, body: res.json() };
    };
    const devices: string[] = [];
    for (let i = 0; i < 6; i++) devices.push((await call(p.token, "POST", "/auth/remember", {})).body.token);
    expect((await post("resume", { token: devices[0] })).status).toBe(401);
    const back = await post("resume", { token: devices[5] });
    expect((await call(back.body.token, "GET", `/players/${p.id}`)).status).toBe(200);
    const left = async () => (await db.query("select count(*)::int as n from home_remembered_login r join home_account a on a.user_id = r.user_id join home_player p on p.account_id = a.id where p.id = $1", [p.id])).rows[0].n;
    expect(await left()).toBe(5);
    await post("forget", { token: devices[5] });
    expect((await post("resume", { token: devices[5] })).status).toBe(401);
    expect(await left()).toBe(4);
  });

  it("writes only the pieces that changed", async () => {
    const p = await newPlayer();
    const url = `/players/${p.id}/items`;
    const rows = async (table: string, holder: string) => (await db.query<{ id: number }>(
      `select x.id from ${table} x join ${holder} h on h.id = x.${holder.replace("home_", "")}_id where h.player_id = $1 order by x.id`, [p.id])).rows.map((r) => r.id);
    const bag = () => rows("home_inventoryitem", "home_inventory");
    const worn = () => rows("home_equipmentitem", "home_equipment");
    const [bagBefore, wornBefore] = [await bag(), await worn()];
    await call(p.token, "POST", `${url}/move`, { from: 1, to: 0 });
    expect((await bag()).filter((id) => bagBefore.includes(id))).toHaveLength(bagBefore.length - 2);
    expect(await worn()).toEqual(wornBefore);

    const off = (await call(p.token, "POST", `${url}/unequip`, { slot: "weapon" })).body;
    expect((await worn()).every((id) => wornBefore.includes(id))).toBe(true);
    const column = async () => (await db.query("select weapon_id from home_equipment where player_id = $1", [p.id])).rows[0].weapon_id;
    expect(await column()).toBeNull();
    const on = (await call(p.token, "POST", `${url}/equip`, { index: off.bag.length - 1 })).body;
    expect(on.equipment.weapon).toBe("espada_basica");
    expect(await worn()).toContain(await column());
    // What was answered is what is kept.
    expect((await call(p.token, "GET", url)).body).toEqual(on);
  });

  it("gives a name to only one of two sign-ups at the same instant, whatever the capitals", async () => {
    const signUp = (email: string, name: string) => app.inject({
      method: "POST", url: "/auth/register", payload: { email, password: "senha123", character: { name, vocation: "Knight" } } });
    const all = await Promise.all([signUp("race1@example.com", "Corrida"), signUp("race2@example.com", "CORRIDA"), signUp("race3@example.com", "corrida")]);
    expect(all.map((r) => r.statusCode).sort()).toEqual([201, 409, 409]);
    expect(all.filter((r) => r.statusCode === 409).map((r) => r.json().error)).toEqual(["NAME_TAKEN", "NAME_TAKEN"]);
    expect((await db.query("select count(*)::int as n from home_customuser where email like 'race%'")).rows[0].n).toBe(1);
  });

  it("makes the indexes of 040 even when a name already repeats, and its undo takes only them away", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const made = async () => (await db.query<{ name: string; def: string }>(
      "select indexname as name, indexdef as def from pg_indexes where indexname like 'api\\_home%' order by 1")).rows;
    const before = await made();
    expect(before.length).toBeGreaterThan(20);
    const others = async () => (await db.query("select count(*)::int as n from pg_indexes where schemaname = 'public'")).rows[0].n;
    const total = await others();
    await run("undo/040_undo.sql");
    expect([await made(), await others()]).toEqual([[], total - before.length]);
    const [a, b] = [await newPlayer(), await newPlayer()];
    await db.query("update home_player set name = 'Repetida' where id = $1", [a.id]);
    await db.query("update home_player set name = 'REPETIDA' where id = $1", [b.id]);
    await run("040_indexes_and_unique_names.sql");
    const names = (await made()).find((i) => i.name === "api_home_player_lower_name_idx")!;
    expect(names.def).not.toContain("UNIQUE");
    await db.query("update home_player set name = 'Diferente' where id = $1", [b.id]);
    await run("undo/040_undo.sql");
    await run("040_indexes_and_unique_names.sql");
    expect(await made()).toEqual(before);
  });

  it("reads the spells as the game's own files have them, and takes the ones of 055 and 056 away with their undo", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const fixture = JSON.parse(await readFile(join(MIGRATIONS, "../../tests/fixtures/phase3_content.json"), "utf8"));
    const content = new PgContentRepository(db);
    const spells = async () => Object.fromEntries(await content.spells());
    expect(await spells()).toEqual(fixture.spells);
    await run("undo/056_undo.sql");
    expect(Object.keys(await spells())).toHaveLength(39);
    await run("055_fields_and_supreme_spells.sql");
    await run("056_support_and_supremes_of_the_list.sql");
    expect(await spells()).toEqual(fixture.spells);
  });

  it("takes the keys of 039 away with its undo, and gives them back", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const keys = async () => (await db.query<{ n: number }>("select count(*)::int as n from home_item where item_type = 'key' and status")).rows[0]!.n;
    const p = await newPlayer();
    await services.playerItems!.give(p.id, [{ id: "chave_de_madeira", qty: 2 }]);
    expect(await keys()).toBe(6);
    await run("undo/039_undo.sql");
    expect(await keys()).toBe(3);
    await run("039_keys_of_six_chests.sql");
    expect(await keys()).toBe(6);
    expect((await services.playerItems!.counts(p.id, ["chave_de_madeira"])).chave_de_madeira ?? 0).toBe(0);
  });

  it("changes the first weapons with 042, keeps a value changed by hand, and gives them back with its undo", async () => {
    const run = async (file: string) => db.query(await readFile(join(MIGRATIONS, file), "utf8"));
    const attack = async (key: string) => Number((await db.query<{ a: number }>(
      "select equipment_attack as a from home_item where game_key = $1", [key])).rows[0]!.a);
    const { items } = JSON.parse(await readFile(new URL("../../../items/data/items.json", import.meta.url), "utf8")) as
      { items: Record<string, { attack?: number }> };
    for (const key of ["varinha_basica", "cajado_basico", "espada_de_espinho", "flecha_basica"]) {
      expect(await attack(key), key).toBe(items[key]!.attack);
    }
    await run("undo/042_undo.sql");
    expect(await attack("varinha_basica")).toBe(5);
    await db.query("update home_item set equipment_attack = 7 where game_key = 'maca'");
    await run("042_balance_first_weapons.sql");
    expect(await attack("varinha_basica")).toBe(22);
    expect(await attack("maca")).toBe(7);
    await db.query("update home_item set equipment_attack = 20 where game_key = 'maca'");
  });

  it("leaves at most six kinds of monsters in a stage with 053 and brings the others back with its undo", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const kinds = async () => (await db.query<{ stage: string; n: number }>(
      `select l.game_key as stage, count(*)::int as n from home_locationmonster lm
         join home_location l on l.id = lm.location_id join home_monster m on m.id = lm.monster_id
        where lm.quantity > 0 and m.race <> 'boss' group by 1 order by 1`)).rows;
    const trimmed = await kinds();
    expect(trimmed.filter((s) => s.n > 6)).toEqual([]);
    await run("undo/053_undo.sql");
    expect((await kinds()).find((s) => s.stage === "lich_inferno")?.n).toBe(13);
    await run("053_fewer_monsters_per_stage.sql");
    expect(await kinds()).toEqual(trimmed);
  });

  it("gives the weapons their element with 052 and takes it back with its undo", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const elemental = async () => (await db.query<{ n: number }>("select count(*)::int as n from home_item where dano_elemental is not null")).rows[0]!.n;
    const filled = await elemental();
    await run("undo/052_undo.sql");
    expect(await elemental()).toBe(filled - 50);
    await run("052_weapon_elements.sql");
    expect(await elemental()).toBe(filled);
  });

  it("says what each piece protects from with 051, wears a trinket, and puts it back in the bag with its undo", async () => {
    const p = await newPlayer();
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const { items } = JSON.parse(await readFile(new URL("../../../items/data/items.json", import.meta.url), "utf8")) as
      { items: Record<string, { slot: string; protects?: Record<string, number>; element?: string }> };
    const sent = (await call(p.token, "GET", "/content")).body.items as typeof items;
    for (const [key, item] of Object.entries(items)) {
      expect(sent[key]?.protects, key).toEqual(item.protects);
      expect(sent[key]?.slot, key).toBe(item.slot);
      expect(sent[key]?.element, key).toBe(item.element);
    }
    await db.query("update home_player set level = 20 where id = $1", [p.id]);
    await services.playerItems!.give(p.id, [{ id: "tocha_acesa", qty: 1 }]);
    const bag = (await call(p.token, "GET", `/players/${p.id}/items`)).body.bag as { id: string }[];
    const worn = await call(p.token, "POST", `/players/${p.id}/items/equip`, { index: bag.findIndex((s) => s.id === "tocha_acesa") });
    expect(worn.body.equipment.trinket).toBe("tocha_acesa");
    const inBag = async () => Number((await db.query<{ n: number }>(
      `select count(*)::int as n from home_inventoryitem x join home_inventory i on i.id = x.inventory_id join home_item t on t.id = x.item_id
        where i.player_id = $1 and t.game_key = 'tocha_acesa'`, [p.id])).rows[0]!.n);
    expect(await inBag()).toBe(0);
    await run("undo/051_undo.sql");
    expect(await inBag()).toBe(1);
    await run("051_elements.sql");
    expect((await call(p.token, "GET", `/players/${p.id}/items`)).body.equipment.trinket).toBeUndefined();
  });

  it("moves the rarities raised before 038 to the pieces, and back with its undo", async () => {
    const p = await newPlayer();
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const worn = async () => (await call(p.token, "GET", `/players/${p.id}/items`)).body.equipment_quality;
    await db.query("insert into home_forge_upgrade (player_id, item_key, tier, rarities_gained) values ($1, 'espada_basica', 10, 2)", [p.id]);
    await run("038_rarity_of_each_piece.sql");
    const attack = (await db.query<{ n: number }>("select greatest(1, round(equipment_attack * 0.5))::int as n from home_item where game_key = 'espada_basica'")).rows[0]!.n;
    const quality = { rarity: "rare", attack };
    expect((await worn()).weapon).toMatchObject(quality);
    expect(Object.keys(await worn())).toEqual(["weapon"]);
    await run("undo/038_undo.sql");
    await run("038_rarity_of_each_piece.sql");
    expect((await worn()).weapon).toMatchObject(quality);
  });

  it("wears the gear and its enchantment once per hunt, and repairs once", async () => {
    const p = await newPlayer();
    await setGold(p.id, 1000);
    const { rows: [sword] } = await db.query("select max_durability from home_item where game_key = 'espada_basica'");
    expect(sword.max_durability).toBe(40);
    await services.playerItems!.give(p.id, [{ id: "espada_basica", qty: 1 }]);
    const bag = (await call(p.token, "GET", `/players/${p.id}/items`)).body.bag as { id: string }[];
    const worn = await call(p.token, "POST", `/players/${p.id}/items/equip`, { index: bag.findIndex((b) => b.id === "espada_basica") });
    expect(worn.body.equipment.weapon).toBe("espada_basica");
    await services.playerItems!.give(p.id, [{ id: "cristal_flamejante", qty: 5 }, { id: "marfim_afiado", qty: 3 }]);
    expect((await call(p.token, "POST", `/players/${p.id}/enchantments`, { kind: "lamina_ardente" })).body.active)
      .toEqual([{ kind: "lamina_ardente", itemKey: "espada_basica", usesLeft: 40 }]);

    const { body: run } = await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
    const end = () => call(p.token, "POST", `/players/${p.id}/stages/dark_forest/runs`, { runId: run.runId, cleared: false, kills: 0 });
    expect(statuses(await Promise.all([end(), end(), end()]))).toEqual([201, 409, 409]);
    const left = async () => (await call(p.token, "GET", `/players/${p.id}/wear`)).body.wear.find((w: { itemKey: string }) => w.itemKey === "espada_basica")?.usesLeft;
    expect(await left()).toBe(39);
    // Several at once are counted one after the other.
    const uow = new PgUnitOfWork(db);
    await Promise.all(Array.from({ length: 5 }, () => uow.run(() => services.wear.spendUse(p.id))));
    expect(await left()).toBe(34);
    expect((await call(p.token, "GET", `/players/${p.id}/enchantments`)).body.active[0].usesLeft).toBe(34);

    const fix = () => call(p.token, "POST", `/players/${p.id}/wear/repair`, { item: "espada_basica" });
    expect(statuses(await Promise.all([fix(), fix(), fix()]))).toEqual([200, 422, 422]);
    expect(await left()).toBeUndefined();
  });

  it("pays a hunt once, however many times its end arrives", async () => {
    const p = await newPlayer();
    const { body: run } = await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
    await db.query("update home_activepvecombat set start_time = start_time - interval '310 seconds' where run_id = $1", [run.runId]);
    const end = () => call(p.token, "POST", `/players/${p.id}/stages/dark_forest/runs`, { runId: run.runId, cleared: true, kills: 100 });
    const answers = await Promise.all([end(), end(), end(), end(), end()]);
    expect(statuses(answers)).toEqual([201, 409, 409, 409, 409]);
    const paid = answers.find((a) => a.status === 201)!.body;
    expect(paid).toMatchObject({ runs: 1, clears: 1, run: { cleared: true, kills: 100 } });
    expect(paid.gold.gained).toBeGreaterThan(0);
    const { rows } = await db.query("select currency, reason from home_gold_ledger where player_id = $1 and ref like $2 order by reason", [p.id, `%${run.runId}%`]);
    expect(rows.filter((r) => r.currency === "gold")).toHaveLength(1);
    const items = (await call(p.token, "GET", `/players/${p.id}/items`)).body;
    expect(items).toEqual(paid.items);
  });

  it("undoes the whole hunt when one of its parts fails", async () => {
    const p = await newPlayer();
    const { body: run } = await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
    await db.query("update home_activepvecombat set start_time = start_time - interval '310 seconds' where run_id = $1", [run.runId]);
    const items = services.playerItems!;
    const grant = items.grantLoot;
    items.grantLoot = async () => { throw new Error("the last step failed"); };
    const end = () => call(p.token, "POST", `/players/${p.id}/stages/dark_forest/runs`, { runId: run.runId, cleared: true, kills: 50 });
    try {
      expect((await end()).status).toBe(500);
    } finally {
      items.grantLoot = grant;
    }
    expect((await db.query("select 1 from home_pvecombatlog where player_id = $1", [p.id])).rowCount).toBe(0);
    // Nothing was lost: the same end can be sent again.
    expect((await end()).body).toMatchObject({ runs: 1, clears: 1 });
  });

  it("counts every experience gain that arrives at the same time", async () => {
    const p = await newPlayer();
    await Promise.all(Array.from({ length: 8 }, () => services.players.grantExperience(p.id, 5)));
    const { rows } = await db.query("select experience, level from home_player where id = $1", [p.id]);
    const once = await newPlayer();
    await services.players.grantExperience(once.id, 40);
    expect(rows).toEqual((await db.query("select experience, level from home_player where id = $1", [once.id])).rows);
  });

  it("never lets an account pass its number of characters", async () => {
    const p = await newPlayer();
    const made = await Promise.all(Array.from({ length: 12 }, (_, i) =>
      call(p.token, "POST", "/players", { name: `Lotado ${"abcdefghijkl"[i]}`, vocationId: 1 })));
    expect(made.filter((m) => m.status === 201)).toHaveLength(5);
    expect(made.filter((m) => m.status === 422)).toHaveLength(7);
  });

  it("gives a name to only one of two characters asking for it at once", async () => {
    const [a, b] = [await newPlayer(), await newPlayer()];
    const ask = (p: { token: string }) => call(p.token, "POST", "/players", { name: "Disputado", vocationId: 1 });
    expect(statuses(await Promise.all([ask(a), ask(b)]))).toEqual([201, 409]);
  });

  it("sells an offer to one buyer, and pays the seller once", async () => {
    const seller = await newPlayer();
    const buyers = [await newPlayer(), await newPlayer()];
    const bag = (await call(seller.token, "GET", `/players/${seller.id}/items`)).body.bag as { id: string }[];
    const item = bag[0]!.id;
    for (const b of buyers) await setGold(b.id, 1_000);
    const before = (await call(seller.token, "GET", `/players/${seller.id}/gold`)).body.gold;
    const offer = await call(seller.token, "POST", `/players/${seller.id}/market`, { item, quantity: 1, price: 100, currency: "gold" });
    expect(offer.status).toBe(200);
    const listing = (await db.query<{ id: number }>("select id from home_marketitem where seller_id = $1", [seller.id])).rows[0]!.id;
    const bought = await Promise.all(buyers.map((b) => call(b.token, "POST", `/players/${b.id}/market/${listing}/buy`)));
    expect(bought.filter((b) => b.status === 200)).toHaveLength(1);
    const gold = await db.query<{ balance: number }>("select balance from home_player where id = any($1::bigint[]) order by balance", [buyers.map((b) => b.id)]);
    expect(gold.rows.map((r) => r.balance)).toEqual([900, 1_000]);
    const after = (await call(seller.token, "GET", `/players/${seller.id}/gold`)).body.gold;
    expect(after - before).toBeGreaterThan(0);
    expect(after - before).toBeLessThanOrEqual(100);
  });

  it("founds a guild, takes a member in and closes it", async () => {
    const [leader, member] = [await newPlayer(), await newPlayer()];
    await setGems(leader.id, 100);
    expect((await call(leader.token, "POST", `/players/${leader.id}/guild`, { name: "Os Primeiros" })).status).toBe(201);
    const guild = (await db.query<{ id: number }>("select id from home_guild where name = 'Os Primeiros'")).rows[0]!.id;
    expect((await call(member.token, "POST", `/players/${member.id}/guild/requests`, { guildId: guild })).status).toBe(200);
    const request = (await db.query<{ id: number }>("select id from home_guildjoinrequest where player_id = $1", [member.id])).rows[0]!.id;
    expect((await call(leader.token, "POST", `/players/${leader.id}/guild/requests/${request}/accept`)).status).toBe(200);
    // Both leave at once: the guild ends with no member and closed, never with a lost leader.
    const left = await Promise.all([leader, member].map((p) => call(p.token, "POST", `/players/${p.id}/guild/leave`)));
    expect(statuses(left)).toEqual([200, 200]);
    expect((await db.query("select is_deleted from home_guild where id = $1", [guild])).rows).toEqual([{ is_deleted: true }]);
  });

  it("takes the gold and the gems of what is bought, once", async () => {
    const p = await newPlayer();
    await setGold(p.id, 5_000);
    await setGems(p.id, 1_000);
    const outfit = (await db.query<{ game_key: string; price_gems: number }>("select game_key, price_gems from home_outfit where price_gems > 0 order by game_order limit 1")).rows[0]!;
    const buys = await Promise.all([1, 2, 3].map(() => call(p.token, "POST", `/players/${p.id}/outfits/buy`, { outfit: outfit.game_key })));
    expect(buys.filter((b) => b.status === 200)).toHaveLength(1);
    expect((await call(p.token, "GET", `/players/${p.id}/gems`)).body.gems).toBe(1_000 - outfit.price_gems);
    await db.query("update home_player set dust = 100 where id = $1", [p.id]);
    const { equipment } = (await call(p.token, "GET", `/players/${p.id}/items`)).body as { equipment: Record<string, string> };
    const forged = await call(p.token, "POST", `/players/${p.id}/forge`, { item: equipment.weapon });
    expect(forged.status).toBe(200);
    const spent = await db.query<{ total: number; left: number }>(
      `select sum(l.amount)::int as total, min(p.balance)::int as left from home_gold_ledger l join home_player p on p.id = l.player_id
        where p.id = $1 and l.currency = 'gold' and l.reason = 'forge'`, [p.id]);
    expect(spent.rows[0]!.total).toBeLessThan(0);
    expect(spent.rows[0]!.left).toBe(5_000 + spent.rows[0]!.total);
  });

  it("sells an outfit drawn for one vocation only to it", async () => {
    const [knight, paladin] = [await newPlayer("Knight"), await newPlayer("Paladin")];
    await setGems(knight.id, 100);
    await setGems(paladin.id, 100);
    const bought = await Promise.all([knight, paladin].map((p) => call(p.token, "POST", `/players/${p.id}/outfits/buy`, { outfit: "arqueiro_celeste" })));
    expect(bought.map((b) => b.status)).toEqual([404, 200]);
    expect(bought[1]!.body).toMatchObject({ worn: "arqueiro_celeste", gems: 20 });
  });

  it("never makes the changes of one character wait on each other in a circle", async () => {
    const p = await newPlayer();
    await setGold(p.id, 50_000);
    await setGems(p.id, 1_000);
    const merchants = (await call(p.token, "GET", "/content")).body.merchants as Record<string, { items: string[] }>;
    const prices = await db.query<{ game_key: string }>(
      "select game_key from home_item where game_key = any($1) and price_to_sell > 0 and price_to_buy between 1 and 100 and stackable limit 1",
      [Object.values(merchants).flatMap((m) => m.items)]);
    const item = prices.rows[0]!.game_key;
    const buy = () => call(p.token, "POST", `/players/${p.id}/shop/buy`, { item, quantity: 2 });
    const sell = () => call(p.token, "POST", `/players/${p.id}/shop/sell`, { item, quantity: 1 });
    expect((await buy()).status).toBe(200);
    for (let round = 0; round < 6; round++) {
      const { body: run } = await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
      await db.query("update home_activepvecombat set start_time = start_time - interval '310 seconds' where run_id = $1", [run.runId]);
      const all = await Promise.all([
        call(p.token, "POST", `/players/${p.id}/stages/dark_forest/runs`, { runId: run.runId, cleared: true, kills: 20 }).then((r) => r.status),
        services.gems.reward(p.id, 5, "raid", `raid:test:${round}`).then((r) => r.gained),
        services.gems.spendRevive(p.id, randomUUID()).then((r) => r.spent),
        buy().then((r) => r.status), sell().then((r) => r.status), buy().then((r) => r.status), sell().then((r) => r.status),
      ]);
      expect(all).toEqual([201, 5, GEM_RULES.revive, 200, 200, 200, 200]);
    }
  });

  it("holds a character once per change, and the next change waits for it", async () => {
    const p = await newPlayer();
    const order: string[] = [];
    let holding = () => {};
    const held = new Promise<void>((resolve) => { holding = resolve; });
    const first = db.transaction(async () => {
      await db.lockPlayer(p.id);
      await db.lockPlayer(p.id);
      holding();
      await db.query("select pg_sleep(0.2)");
      order.push("first");
    });
    await held;
    // Undone at the end: what it held is free again for the next one.
    const second = db.transaction(async () => {
      await db.lockPlayer(p.id);
      order.push("second");
      throw new Error("undone");
    }).catch(() => undefined);
    await Promise.all([first, second]);
    await db.transaction(() => db.lockPlayer(p.id));
    expect(order).toEqual(["first", "second"]);
  });

  it("pays the same thing once, even asked by two characters of the account at the same time", async () => {
    const p = await newPlayer();
    const vocationId = (await call(p.token, "GET", `/players/${p.id}`)).body.vocationId;
    const sister = await call(p.token, "POST", "/players", { name: "Irma gemea", vocationId });
    const both = [p.id, sister.body.id as number];
    await Promise.all([...both, ...both].map((id) => services.gems.ensureWelcome(id)));
    const { rows } = await db.query<{ coins: number; entries: number }>(
      `select a.coins, (select count(*)::int from home_gold_ledger where reason = 'welcome' and player_id = any($2)) as entries
         from home_player p join home_account a on a.id = p.account_id where p.id = $1`, [p.id, both]);
    expect(rows[0]).toEqual({ coins: 30, entries: 1 });

    // A price already paid says so, with or without what to pay it again.
    const goldLedger = new PgGoldRepository(db);
    const before = await services.gold.balance(p.id);
    const pay = (amount: number) => goldLedger.spend(p.id, amount, "market_buy", "one-offer");
    expect((await Promise.all([pay(10), pay(10), pay(10)])).filter((r) => r.done)).toHaveLength(1);
    expect(await pay(1_000_000)).toEqual({ done: false, repeated: true, balance: before - 10 });
    expect(await goldLedger.spend(p.id, 1_000_000, "market_buy", "another")).toEqual({ done: false, repeated: false, balance: before - 10 });
  });

  it("gives up on a query that never ends and leaves nothing half made", async () => {
    const p = await newPlayer();
    const url = new URL(SERVER!);
    url.pathname = (await db.query<{ name: string }>("select current_database() as name")).rows[0]!.name;
    const quick = createPool(url.href, { onError: () => undefined, queryTimeoutMs: 200 });
    const started = Date.now();
    await expect(quick.transaction(async (c) => {
      await c.query("update home_player set health = 1 where id = $1", [p.id]);
      await c.query("select pg_sleep(3)");
    })).rejects.toThrow("Query read timeout");
    expect(Date.now() - started).toBeLessThan(1500);
    // The connection was thrown away, so the next change gets a good one and the first was undone.
    const { rows } = await quick.query<{ health: number }>("select health from home_player where id = $1", [p.id]);
    expect(rows[0]!.health).toBeGreaterThan(1);
    await quick.end();
  });

  it("shows the welcome gems in every part of the first town, paid once", async () => {
    const p = await newPlayer();
    const answers = await Promise.all([1, 2, 3].map(() => call(p.token, "GET", `/players/${p.id}/town`)));
    for (const { status, body } of answers) expect([status, body.gems.gems, body.outfits.gems, body.gold.gold]).toEqual([200, 30, 30, 300]);
  });

  it("fights a ranked duel and puts both in the season", async () => {
    const [a, b] = [await newPlayer("Knight"), await newPlayer("Sorcerer")];
    const duel = await services.duels.fight(a.id, b.id);
    const mine = (await call(a.token, "GET", `/players/${a.id}/duels`)).body;
    expect(mine.position).toBeGreaterThan(0);
    const table = (await call(a.token, "GET", "/duels")).body;
    expect(JSON.stringify(table)).toContain(duel.challenger.name);
    expect(JSON.stringify(table)).toContain(duel.opponent.name);
  });

  it("takes stamina once for each trip, even when two leave together", async () => {
    const p = await newPlayer();
    // The site fills the column with its own 2520: that is a full bar.
    expect((await call(p.token, "GET", `/players/${p.id}/stamina`)).body).toMatchObject({ current: 30, max: 30, nextIn: 0 });
    await db.query("update home_player set stamina_amount = 4, stamina_updated_at = now() - interval '11 minutes' where id = $1", [p.id]);
    const trips = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {})));
    expect(statuses(trips)).toEqual([201, 422]);
    const { current, nextIn } = (await call(p.token, "GET", `/players/${p.id}/stamina`)).body;
    expect(current).toBe(0);
    expect(nextIn).toBeGreaterThan(500);
    expect(nextIn).toBeLessThanOrEqual(540);
  });

  it("closes the open hunt when the character starts training", async () => {
    const p = await newPlayer();
    const { body: run } = await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
    expect((await call(p.token, "POST", `/players/${p.id}/training/start`)).status).toBeLessThan(300);
    expect((await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/runs`, { runId: run.runId, cleared: false, kills: 5 })).status).toBe(409);
    expect((await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {})).body.error).toBe("TRAINING_ACTIVE");
    const claims = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/training/claim`)));
    expect(statuses(claims)).toEqual([200, 409]);
  });

  it("pays an offline hunt once and leaves it out of the ranking", async () => {
    const p = await newPlayer();
    const starts = await Promise.all([{ stageId: "dark_forest" }, {}].map((body) => call(p.token, "POST", `/players/${p.id}/training/start`, body)));
    expect(statuses(starts)).toEqual([201, 409]);
    await db.query("update home_idle_training set started_at = now() - interval '13 hours', stage_key = 'dark_forest' where player_id = $1", [p.id]);
    expect((await call(p.token, "GET", `/players/${p.id}/training`)).body).toMatchObject({ stageId: "dark_forest", experienceReady: 36, goldReady: 80 });
    const claims = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/training/claim`)));
    expect(statuses(claims)).toEqual([200, 409]);
    const paid = claims.find((c) => c.status === 200)!.body;
    expect(paid).toMatchObject({ kills: 160, experience: { gained: 36 }, gold: { gained: 80 } });
    expect(paid.loot.length + paid.lootLost).toBeGreaterThan(1);
    expect((await call(p.token, "GET", `/players/${p.id}/stages`)).body.items).toEqual([]);
  });

  it("changes the password with one code, one time, and ends the older login", async () => {
    const p = await newPlayer();
    expect((await call(p.token, "POST", "/auth/forgot-password", { email: p.email })).status).toBe(202);
    await expect.poll(() => mailer.sent.at(-1)?.to).toBe(p.email);
    const code = /(\d{6})/.exec(mailer.sent.at(-1)!.text)![1]!;
    const reset = (password: string) => call(p.token, "POST", "/auth/reset-password", { email: p.email, code, password });
    expect(statuses(await Promise.all([reset("nova-senha-1"), reset("nova-senha-2")]))).toEqual([200, 400]);
    expect((await call(p.token, "GET", "/auth/me")).status).toBe(401);
  });

  it("counts the bestiary and pays each step once", async () => {
    const p = await newPlayer();
    const { creatures } = (await call(p.token, "GET", "/stages/dark_forest/info")).body.loot.monsters;
    const key = creatures[0].key as string;
    const add = (kills: number) => services.bestiary.recordRun(p.id, "dark_forest", { [key]: kills, nobody: 50 }, 200);
    expect(await add(60)).toEqual([]);
    expect(await add(60)).toMatchObject([{ key, kills: 100 }]);
    const { monsters } = (await call(p.token, "GET", `/players/${p.id}/bestiary`)).body;
    expect(monsters.length).toBeGreaterThan(80);
    expect(monsters.find((m: { key: string }) => m.key === key)).toMatchObject({ kills: 120, claimed: 0 });
    const claims = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/bestiary/${key}/claim`)));
    expect(statuses(claims)).toEqual([200, 409]);
  });

  it("sells the VIP for gems, and its days add up", async () => {
    const p = await newPlayer();
    await services.gems.reward(p.id, 700, "exchange_back", "test");
    const buys = await Promise.all([1, 2, 3].map(() => call(p.token, "POST", `/players/${p.id}/vip`, { plan: "week" })));
    expect(statuses(buys)).toEqual([200, 200, 422]);
    const { until, active } = (await call(p.token, "GET", `/players/${p.id}/vip`)).body;
    expect(active).toBe(true);
    expect((Date.parse(until) - Date.now()) / 86_400_000).toBeCloseTo(14, 1);
  });

  it("sells gems for Pix and gives them once", async () => {
    const p = await newPlayer();
    const bought = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/gem-shop`, { pack: "medium" })));
    expect(statuses(bought)).toEqual([201, 201]);
    const { order } = bought[0]!.body;
    expect(bought[1]!.body.order.id).toBe(order.id);
    expect((await call(p.token, "GET", `/players/${p.id}/gem-shop`)).body.waiting).toMatchObject({ pack: "medium", gems: 1000, cents: 2990 });
    const { rows } = await db.query("select payment_id, amount from home_transaction where id = $1", [order.id]);
    payments.set(rows[0].payment_id, "paid", 2990);
    const notice = () => app.inject({ method: "POST", url: `/payments/mercado-pago?data.id=${rows[0].payment_id}`, headers: { "x-signature": "genuine" } });
    const seen = await Promise.all([notice(), notice(), call(p.token, "GET", `/players/${p.id}/gem-shop/${order.id}`)]);
    expect(seen.map((r) => "statusCode" in r ? r.statusCode : r.status)).toEqual([200, 200, 200]);
    expect((await call(p.token, "GET", `/players/${p.id}/gem-shop`)).body.gems).toBe(1030);
    payments.set(rows[0].payment_id, "refunded", 2990);
    await Promise.all([notice(), notice()]);
    expect((await call(p.token, "GET", `/players/${p.id}/gem-shop`)).body).toMatchObject({ gems: 30, waiting: null });
  });

  it("drinks one stamina potion a day", async () => {
    const p = await newPlayer();
    await call(p.token, "GET", `/players/${p.id}/items`);
    await services.gold.grant(p.id, 2_000, "bestiary", "test");
    expect((await call(p.token, "POST", `/players/${p.id}/shop/buy`, { merchant: "alchemy", item: "potion_stamina", quantity: 2 })).status).toBe(200);
    await call(p.token, "POST", `/players/${p.id}/stages/dark_forest/start`, {});
    await db.query("update home_player set stamina_amount = 5, stamina_updated_at = now() where id = $1", [p.id]);
    const { bag } = (await call(p.token, "GET", `/players/${p.id}/items`)).body;
    const index = bag.findIndex((i: { id: string }) => i.id === "potion_stamina");
    const drinks = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/items/use`, { index })));
    expect(statuses(drinks)).toEqual([200, 422]);
    expect((await call(p.token, "GET", `/players/${p.id}/stamina`)).body).toMatchObject({ current: 15, potion: { available: false } });
  });

  it("sells an offer of gems to only one buyer, and never locks two who trade with each other", async () => {
    const [a, b, c] = [await newPlayer(), await newPlayer(), await newPlayer()];
    const offer = async (p: typeof a) => {
      await services.gems.reward(p.id, 50, "exchange_back", "test");
      await services.gold.grant(p.id, 5_000, "bestiary", "test");
      return (await call(p.token, "POST", `/players/${p.id}/gem-offers`, { gems: 50, gold: 1_000 })).body.id as number;
    };
    const [ofA, ofB] = [await offer(a), await offer(b)];
    await offer(c);
    const buy = (p: typeof a, id: number) => call(p.token, "POST", `/players/${p.id}/gem-offers/${id}/buy`);
    expect(statuses(await Promise.all([buy(b, ofA), buy(a, ofB), buy(c, ofA)]))).toEqual([200, 200, 404]);
    const ledger = await db.query("select count(*)::int as n from home_gold_ledger where reason in ('exchange_buy', 'exchange_sale') and ref = $1", [String(ofA)]);
    expect(ledger.rows[0].n).toBe(3);
    expect((await call(a.token, "GET", `/players/${a.id}/gem-offers`)).body.offers).toMatchObject([{ gems: 50, gold: 1_000 }]);
    // They are in the market's tables, but the market neither shows nor sells them.
    const [left] = (await db.query("select o.id::int as id from home_marketitem o join home_item i on i.id = o.item_id where i.game_key = 'gem'")).rows;
    expect((await call(a.token, "GET", "/market?pageSize=40")).body.items.filter((l: { itemKey: string }) => l.itemKey === "gem")).toEqual([]);
    expect((await call(c.token, "GET", `/players/${c.id}/market`)).body.listings).toEqual([]);
    expect((await call(a.token, "POST", `/players/${a.id}/market/${left.id}/buy`)).body.error).toBe("LISTING_GONE");
    expect((await call(c.token, "POST", `/players/${c.id}/market/${left.id}/cancel`)).body.error).toBe("LISTING_GONE");
    expect((await db.query("select count(*)::int as n from home_markettransactionlog x join home_item i on i.id = x.item_id where i.game_key = 'gem'")).rows[0].n).toBe(2);
  });

  it("spends each training point once, even with two requests at the same time", async () => {
    const p = await newPlayer();
    expect((await call(p.token, "GET", `/players/${p.id}/skills`)).body).toMatchObject({ points: 0, skills: [{ step: 0 }, { step: 0 }] });
    await services.skills.reward(p.id, 24);
    const trains = await Promise.all(["attack", "defense", "attack"].map((skill) => call(p.token, "POST", `/players/${p.id}/skills/train`, { skill })));
    expect(statuses(trains)).toEqual([200, 200, 422]);
    const { points, skills } = (await call(p.token, "GET", `/players/${p.id}/skills`)).body;
    expect(points + skills.reduce((sum: number, s: { step: number }) => sum + (s.step === 1 ? 10 : s.step === 2 ? 25 : 0), 0)).toBe(24);
  });

  it("sells the items a character doesn't want as the hunt ends", async () => {
    const p = await newPlayer();
    const { items } = (await call(p.token, "GET", "/content")).body;
    const [id, item] = Object.entries(items as Record<string, { sell: number; type: string }>).find(([, i]) => i.sell > 0 && i.type === "material")!;
    for (let twice = 0; twice < 2; twice++) await call(p.token, "POST", `/players/${p.id}/loot-filter`, { item: id, ignored: true });
    expect((await call(p.token, "GET", `/players/${p.id}/loot-filter`)).body.ignored).toEqual([id]);
    const plan = { drops: [{ kill: 1, monster: "skeleton", id, qty: 3 }], boss: [] };
    const got = await services.lootFilter.deliver(p.id, plan, { kills: 10, cleared: false }, "run:test");
    expect(got).toMatchObject({ loot: [], lootLost: 0, sold: { items: 3, gold: 3 * item.sell } });
    expect((await call(p.token, "GET", `/players/${p.id}/gold`)).body.gold).toBe(got.balance);
    expect((await call(p.token, "POST", `/players/${p.id}/loot-filter`, { item: id, ignored: false })).body.ignored).toEqual([]);
  });

  it("tells a story whose every chapter can be done, and pays each once", async () => {
    const { rows: wrong } = await db.query(
      `select q.game_key from home_quest q
        where q.game_key is not null and not case when q.kind = 'kills'
          then exists (select 1 from home_monster m join home_locationmonster lm on lm.monster_id = m.id and lm.quantity > 0
                         join home_location l on l.id = lm.location_id and l.status and l.game_key is not null
                        where m.game_key = q.target_key and m.status and l.level_requirement <= q.required_level)
          else exists (select 1 from home_location l where l.game_key = q.target_key and l.status and l.level_requirement <= q.required_level) end`);
    expect(wrong).toEqual([]);

    const p = await newPlayer();
    const { chapters, done } = (await call(p.token, "GET", `/players/${p.id}/quests`)).body;
    expect([done, chapters.length]).toEqual([0, 26]);
    const levels = chapters.map((c: { requiredLevel: number }) => c.requiredLevel);
    expect(levels).toEqual([...levels].sort((a, b) => a - b));
    expect(chapters.every((c: { target: string; targetName: string; reward: { gold: number } }) => c.targetName !== c.target && c.reward.gold > 0)).toBe(true);
    const { rows: [{ n: prizes }] } = await db.query("select count(*)::int as n from home_quest_rewards where quantity is not null");
    expect(chapters.flatMap((c: { reward: { items: unknown[] } }) => c.reward.items)).toHaveLength(prizes);

    const [first, second] = chapters;
    await db.query(`insert into home_monsterkillcount (player_id, monster_id, total_kills) select $1, id, $3 from home_monster where game_key = $2`, [p.id, first.target, first.amount]);
    const claims = await Promise.all([1, 2].map(() => call(p.token, "POST", `/players/${p.id}/quests/${first.key}/claim`)));
    expect(statuses(claims)).toEqual([200, 409]);
    expect((await call(p.token, "POST", `/players/${p.id}/quests/${second.key}/claim`)).body.error).toBe("QUEST_NOT_DONE");
    expect((await call(p.token, "GET", `/players/${p.id}/skills`)).body.points).toBe(first.reward.training);
  });

  it("keeps friends and their messages, and two who ask each other at once become friends", async () => {
    const [a, b] = [await newPlayer(), await newPlayer()];
    const nameOf = async (id: number) => (await db.query<{ name: string }>("select name from home_player where id = $1", [id])).rows[0]!.name;
    const [nameA, nameB] = [await nameOf(a.id), await nameOf(b.id)];
    const asks = await Promise.all([
      call(a.token, "POST", `/players/${a.id}/friends`, { name: nameB.toUpperCase() }), call(b.token, "POST", `/players/${b.id}/friends`, { name: nameA })]);
    expect(statuses(asks)).toEqual([200, 200]);
    expect((await call(a.token, "GET", `/players/${a.id}/friends`)).body.friends).toMatchObject([{ playerId: b.id, status: "friend", unread: 0 }]);

    // A message of the old site is part of the conversation, but doesn't wait to be read.
    await db.query(`insert into home_chatlog (sender_id, receiver_id, message, "timestamp", is_system) values ($1, $2, 'Antiga', now(), false)`, [a.id, b.id]);
    expect((await call(a.token, "POST", `/players/${a.id}/friends/${b.id}/messages`, { text: "Oi, tudo bem?" })).body.messages).toHaveLength(2);
    expect((await call(b.token, "GET", `/players/${b.id}/town`)).body.friends).toEqual({ waiting: 1 });
    expect((await call(b.token, "GET", `/players/${b.id}/friends/${a.id}/messages`)).body.messages.map((m: { text: string }) => m.text)).toEqual(["Antiga", "Oi, tudo bem?"]);
    expect((await call(b.token, "GET", `/players/${b.id}/friends`)).body.friends[0].unread).toBe(0);
    expect((await call(b.token, "DELETE", `/players/${b.id}/friends/${a.id}`)).body.friends).toEqual([]);
    expect((await call(a.token, "POST", `/players/${a.id}/friends/${b.id}/messages`, { text: "Oi" })).body.error).toBe("NOT_FRIENDS");
  });

  it("shows the notes of the game, and 059 to 062 can be undone", async () => {
    expect((await call("", "GET", "/updates")).body.items).toMatchObject([{ title: "Treino, missões e amigos" }]);
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const files = ["059_training_points.sql", "060_story_missions.sql", "061_friend_messages.sql", "062_update_notes.sql"];
    for (const file of [...files].reverse()) await run(`undo/${file.slice(0, 3)}_undo.sql`);
    const left = await db.query(
      `select column_name from information_schema.columns where (table_name, column_name) in
        (('home_player', 'training_points'), ('home_quest', 'game_key'), ('home_quest_rewards', 'quantity'), ('home_chatlog', 'unread'))`);
    expect(left.rows).toEqual([]);
    for (const file of files) await run(file);
    const p = await newPlayer();
    expect((await call(p.token, "GET", `/players/${p.id}/quests`)).body.chapters).toHaveLength(26);
  });

  it("sells potions only at the alchemist, and 057 and 058 can be undone", async () => {
    const run = async (file: string) => db.transaction(async (client) => client.query(await readFile(join(MIGRATIONS, file), "utf8")));
    const sellers = async (item: string) => (await db.query<{ key: string }>(
      "select n.game_key as key from home_npcitemssells x join home_npc n on n.id = x.npc_id where x.itens ? $1 order by 1", [item])).rows.map((r) => r.key);
    const drops = async () => (await db.query<{ n: number }>(
      `select count(*)::int as n from home_monsterloot x join home_item i on i.id = x.item_id
        where i.game_key like 'potion\\_%' and i.status and x.drop_chance > 0`)).rows[0]!.n;
    expect(await sellers("potion_health")).toEqual(["alchemy"]);
    expect(await sellers("potion_mana")).toEqual([]);
    expect(await drops()).toBe(0);

    const p = await newPlayer();
    const { gems: before } = (await call(p.token, "GET", `/players/${p.id}/gems`)).body;
    await call(p.token, "POST", `/players/${p.id}/gem-offers`, { gems: 10, gold: 100 });
    await run("undo/058_undo.sql");
    await run("undo/057_undo.sql");
    expect(await sellers("potion_health")).toEqual(["alchemy", "general", "magic"]);
    expect(await sellers("potion_stamina")).toEqual([]);
    expect(await drops()).toBeGreaterThan(50);
    expect((await call(p.token, "GET", `/players/${p.id}/gems`)).body.gems).toBe(before);
    await run("057_gem_and_potion_day.sql");
    await run("058_potions.sql");
    expect(await sellers("potion_stamina")).toEqual(["alchemy"]);
    expect(await drops()).toBe(0);
  });

  it("keeps the talents and the welcome gems", async () => {
    const p = await newPlayer();
    const gems = await Promise.all([1, 2, 3].map(() => call(p.token, "GET", `/players/${p.id}/gems`)));
    for (const g of gems) expect(g.body.gems).toBe(GEM_RULES.welcome);
    const block = { player: { classes: { knight: { spent_talents: ["vigor"] } } } };
    const saved = await call(p.token, "PUT", `/players/${p.id}/state`, { state: block });
    expect(saved.status).toBe(200);
  });
});
