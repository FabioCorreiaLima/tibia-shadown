import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { buildTestApp } from "./helpers.js";
import { GUILD_RULES } from "../src/modules/guilds/guild.service.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

const auth = (token: string) => ({ authorization: `Bearer ${token}` });

async function character(email: string, name: string) {
  const reg = await app.inject({
    method: "POST", url: "/auth/register",
    payload: { email, password: "senha123", name: "Fabio", character: { name, vocation: "Knight" } },
  });
  const token = reg.json().token as string;
  const id = (await app.inject({ method: "GET", url: "/players", headers: auth(token) })).json().items[0].id as number;
  return { token, id, base: `/players/${id}/guild` };
}

describe("guilds", () => {
  it("founds a guild, takes a member in, passes the lead and closes when empty", async () => {
    ({ app } = await buildTestApp({ startLevel: 20 }));
    const ana = await character("ana@example.com", "Ana Lider");
    const bia = await character("bia@example.com", "Bia Membro");

    expect((await app.inject({ method: "POST", url: ana.base, headers: auth(ana.token), payload: { name: "x" } })).json().error).toBe("GUILD_NAME_INVALID");
    const created = await app.inject({ method: "POST", url: ana.base, headers: auth(ana.token), payload: { name: "  Lobos   da Noite ", description: "Caçadas à noite" } });
    expect(created.statusCode).toBe(201);
    expect([created.json().guild.name, created.json().role]).toEqual(["Lobos da Noite", "leader"]);
    const gems = (await app.inject({ method: "GET", url: `/players/${ana.id}/gems`, headers: auth(ana.token) })).json().gems;
    expect(gems).toBe(30 - GUILD_RULES.createCost);
    expect((await app.inject({ method: "POST", url: bia.base, headers: auth(bia.token), payload: { name: "lobos da noite" } })).json().error).toBe("GUILD_NAME_TAKEN");

    const list = (await app.inject({ method: "GET", url: "/guilds?search=lobo", headers: auth(bia.token) })).json().items;
    expect(list).toHaveLength(1);
    const guildId = list[0].id as number;
    const asked = (await app.inject({ method: "POST", url: `${bia.base}/requests`, headers: auth(bia.token), payload: { guildId } })).json();
    expect(asked.pendingRequest.guildName).toBe("Lobos da Noite");
    expect((await app.inject({ method: "POST", url: `${bia.base}/requests`, headers: auth(bia.token), payload: { guildId } })).statusCode).toBe(409);

    const leaderView = (await app.inject({ method: "GET", url: ana.base, headers: auth(ana.token) })).json();
    expect(leaderView.requests).toHaveLength(1);
    const requestId = leaderView.requests[0].id as number;
    expect((await app.inject({ method: "POST", url: `${bia.base}/requests/${requestId}/accept`, headers: auth(bia.token) })).statusCode).toBe(403);
    const accepted = (await app.inject({ method: "POST", url: `${ana.base}/requests/${requestId}/accept`, headers: auth(ana.token) })).json();
    expect(accepted.members.map((m: { name: string }) => m.name)).toEqual(["Ana Lider", "Bia Membro"]);
    expect(accepted.members.every((m: { vocation: string | null }) => typeof m.vocation === "string")).toBe(true);

    await app.inject({ method: "POST", url: `${ana.base}/leave`, headers: auth(ana.token) });
    const biaView = (await app.inject({ method: "GET", url: bia.base, headers: auth(bia.token) })).json();
    expect([biaView.role, biaView.guild.leaderName]).toEqual(["leader", "Bia Membro"]);
    expect((await app.inject({ method: "GET", url: ana.base, headers: auth(ana.token) })).json().guild).toBeNull();

    await app.inject({ method: "POST", url: `${bia.base}/leave`, headers: auth(bia.token) });
    expect((await app.inject({ method: "GET", url: "/guilds", headers: auth(bia.token) })).json().items).toEqual([]);
  });

  it("lets the leader remove a member and turn a request down", async () => {
    ({ app } = await buildTestApp({ startLevel: 20 }));
    const ana = await character("ana2@example.com", "Ana Dois");
    const bia = await character("bia2@example.com", "Bia Dois");
    const caio = await character("caio2@example.com", "Caio Dois");
    await app.inject({ method: "POST", url: ana.base, headers: auth(ana.token), payload: { name: "Guarda Alta" } });
    const guildId = (await app.inject({ method: "GET", url: "/guilds", headers: auth(ana.token) })).json().items[0].id;
    await app.inject({ method: "POST", url: `${bia.base}/requests`, headers: auth(bia.token), payload: { guildId } });
    await app.inject({ method: "POST", url: `${caio.base}/requests`, headers: auth(caio.token), payload: { guildId } });
    const requests = (await app.inject({ method: "GET", url: ana.base, headers: auth(ana.token) })).json().requests;
    const biaReq = requests.find((r: { name: string }) => r.name === "Bia Dois").id;
    const caioReq = requests.find((r: { name: string }) => r.name === "Caio Dois").id;
    await app.inject({ method: "POST", url: `${ana.base}/requests/${biaReq}/accept`, headers: auth(ana.token) });
    await app.inject({ method: "POST", url: `${ana.base}/requests/${caioReq}/reject`, headers: auth(ana.token) });
    expect((await app.inject({ method: "GET", url: caio.base, headers: auth(caio.token) })).json().pendingRequest).toBeNull();
    const removed = (await app.inject({ method: "POST", url: `${ana.base}/members/${bia.id}/remove`, headers: auth(ana.token) })).json();
    expect(removed.members).toHaveLength(1);
    expect((await app.inject({ method: "GET", url: bia.base, headers: auth(bia.token) })).json().guild).toBeNull();
  });

  it("doesn't take someone out of another guild, or for a leader who no longer leads", async () => {
    const t = await buildTestApp({ startLevel: 20 });
    app = t.app;
    const ana = await character("ana3@example.com", "Ana Tres");
    const bia = await character("bia3@example.com", "Bia Tres");
    await app.inject({ method: "POST", url: ana.base, headers: auth(ana.token), payload: { name: "Torre Velha" } });
    const old = (await t.guildRepo.membershipOf(ana.id))!.guildId;
    t.guildRepo.add(bia.id, old, "Torre Velha");
    const kick = () => app.inject({ method: "POST", url: `${ana.base}/members/${bia.id}/remove`, headers: auth(ana.token) });

    // While the leader's click waits for its turn, the member changes guild
    // (the refused kick undoes that too: here everything shares one transaction).
    const duringTheWait = (change: () => void) => { t.guildRepo.lock = async () => change(); };
    duringTheWait(() => t.guildRepo.add(bia.id, 900, "Torre Nova"));
    expect((await kick()).json().error).toBe("MEMBER_NOT_FOUND");

    // And here it is the lead that passes on.
    t.guildRepo.add(bia.id, old, "Torre Velha");
    duringTheWait(() => t.guildRepo.add(ana.id, old, "Torre Velha"));
    expect((await kick()).json().error).toBe("NOT_GUILD_LEADER");
    expect((await t.guildRepo.membershipOf(bia.id))?.guildId).toBe(old);
  });
});
