import { afterEach, describe, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { FRIEND_RULES } from "../src/modules/friends/friend.service.js";
import { signUp } from "./sign-up.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

async function town() {
  const built = await buildTestApp();
  ({ app } = built);
  const [ana, bia, caio] = [await signUp(app, "Ana"), await signUp(app, "Bia"), await signUp(app, "Caio")];
  const news: number[] = [];
  built.services.friends.onNews = (id) => news.push(id);
  return { ...built, ana, bia, caio, news };
}

describe("friends", () => {
  it("asks, accepts, shows who is online only to a friend, and ends", async () => {
    const { ana, bia, news, services } = await town();
    services.friends.isOnline = (id) => id === bia.id;
    expect((await ana.call("POST", "/friends", { name: "bia" })).json().friends).toMatchObject([{ playerId: bia.id, name: "Bia", status: "sent", online: false }]);
    expect((await ana.call("POST", "/friends", { name: "Bia" })).json().error).toBe("FRIEND_KNOWN");
    expect((await ana.call("POST", `/friends/${bia.id}/accept`)).json().error).toBe("REQUEST_NOT_FOUND");
    expect((await bia.call("GET", "/friends")).json().friends).toMatchObject([{ playerId: ana.id, status: "received" }]);
    expect(await services.friends.waitingFor(bia.id)).toEqual({ waiting: 1 });

    expect((await bia.call("POST", `/friends/${ana.id}/accept`)).json().friends).toMatchObject([{ status: "friend" }]);
    expect((await ana.call("GET", "/friends")).json().friends).toMatchObject([{ status: "friend", online: true }]);
    expect(news).toEqual([bia.id, ana.id]);
    expect((await ana.call("DELETE", `/friends/${bia.id}`)).json().friends).toEqual([]);
    expect((await bia.call("DELETE", `/friends/${ana.id}`)).json().error).toBe("NOT_FRIENDS");
  });

  it("makes friends at once of two who asked each other", async () => {
    const { ana, bia } = await town();
    await ana.call("POST", "/friends", { name: "Bia" });
    expect((await bia.call("POST", "/friends", { name: "Ana" })).json().friends).toMatchObject([{ status: "friend" }]);
    expect((await ana.call("POST", "/friends", { name: "Ana" })).json().error).toBe("FRIEND_SELF");
    expect((await ana.call("POST", "/friends", { name: "Ninguem" })).json().error).toBe("CHARACTER_NOT_FOUND");
  });

  it("carries messages only between friends and marks them read", async () => {
    const { ana, bia, caio, services } = await town();
    const write = (text: string) => ana.call("POST", `/friends/${bia.id}/messages`, { text });
    expect((await write("Oi")).json().error).toBe("NOT_FRIENDS");
    await ana.call("POST", "/friends", { name: "Bia" });
    expect((await write("Oi")).json().error).toBe("NOT_FRIENDS");
    await bia.call("POST", `/friends/${ana.id}/accept`);

    expect((await write("Oi,\n  tudo bem?")).json().messages).toMatchObject([{ from: ana.id, text: "Oi, tudo bem?" }]);
    expect((await write("   ")).statusCode).toBe(400);
    expect((await write("a".repeat(FRIEND_RULES.messageLength + 1))).statusCode).toBe(400);
    expect((await bia.call("GET", "/friends")).json().friends[0].unread).toBe(1);
    expect((await bia.call("GET", `/friends/${ana.id}/messages`)).json().messages).toHaveLength(1);
    expect(await services.friends.waitingFor(bia.id)).toEqual({ waiting: 0 });
    expect((await caio.call("GET", `/friends/${ana.id}/messages`)).json().error).toBe("NOT_FRIENDS");
  });

  it("has a limit for messages in a day and for requests without an answer", async () => {
    const { ana, bia, playerRepo } = await town();
    await ana.call("POST", "/friends", { name: "Bia" });
    await bia.call("POST", `/friends/${ana.id}/accept`);
    for (let i = 0; i < FRIEND_RULES.messagesPerDay; i++) await ana.call("POST", `/friends/${bia.id}/messages`, { text: `${i}` });
    expect((await ana.call("POST", `/friends/${bia.id}/messages`, { text: "mais" })).json().error).toBe("MESSAGE_LIMIT");
    expect((await ana.call("GET", `/friends/${bia.id}/messages`)).json().messages).toHaveLength(FRIEND_RULES.messagesShown);

    const model = playerRepo.players[0]!;
    for (let i = 0; i <= FRIEND_RULES.mostSent; i++) playerRepo.players.push({ ...model, id: 1000 + i, name: `Outro ${i}` });
    for (let i = 0; i < FRIEND_RULES.mostSent; i++) expect((await ana.call("POST", "/friends", { name: `Outro ${i}` })).statusCode).toBe(200);
    expect((await ana.call("POST", "/friends", { name: `Outro ${FRIEND_RULES.mostSent}` })).json().error).toBe("TOO_MANY_FRIEND_REQUESTS");
  });
});

describe("what is new", () => {
  it("answers each note with its title and lines", async () => {
    ({ app } = await buildTestApp());
    expect((await app.inject({ method: "GET", url: "/updates" })).json().items)
      .toEqual([{ date: "1970-01-01T00:00:00.000Z", title: "Versão nova", lines: ["Uma coisa", "Outra"] }]);
  });
});
