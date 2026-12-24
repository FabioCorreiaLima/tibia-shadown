import { afterEach, expect, it } from "vitest";
import type { FastifyInstance } from "fastify";
import { isInternal } from "../src/shared/http/client-address.js";
import { buildTestApp } from "./helpers.js";

let app: FastifyInstance;
afterEach(async () => app?.close());

it("makes two accounts from one network and refuses the third", async () => {
  const t = await buildTestApp({ trustProxy: true, accountsPerAddress: 2 });
  app = t.app;
  const signUp = (address: string, name: string) => app.inject({
    method: "POST", url: "/auth/register", headers: { "cf-connecting-ip": address },
    payload: { email: `${name}@example.com`, password: "senha123", character: { name, vocation: "Knight" } },
  });
  // The accounts count from the sign-up on, before they ask for anything else.
  expect((await signUp("9.9.9.9", "Ana")).statusCode).toBe(201);
  expect((await signUp("9.9.9.9", "Bia")).statusCode).toBe(201);
  const third = await signUp("9.9.9.9", "Caio");
  expect([third.statusCode, third.json().error]).toEqual([409, "TOO_MANY_ACCOUNTS"]);
  expect(t.users.users).toHaveLength(2);

  // Another network, and the ones who already have an account, go on as before.
  expect((await signUp("8.8.8.8", "Caio")).statusCode).toBe(201);
  const login = await app.inject({
    method: "POST", url: "/auth/login", headers: { "cf-connecting-ip": "9.9.9.9" }, payload: { email: "Caio@example.com", password: "senha123" },
  });
  expect(login.statusCode).toBe(200);
});

it("tells the addresses of the hosting from a player's", () => {
  expect(["10.201.3.4", "127.0.0.1", "172.20.0.1", "192.168.0.9", "0:0:0:0::/64", "fd12:0:0:0::/64"].filter((a) => !isInternal(a))).toEqual([]);
  expect(["9.9.9.9", "177.10.2.3", "2804:14c:0:1::/64"].filter(isInternal)).toEqual([]);
});
