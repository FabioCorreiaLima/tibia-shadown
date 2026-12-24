import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { addressId } from "../../shared/http/fields.js";
import { idParam } from "../../shared/http/pagination.js";
import type { WorldService } from "./world.service.js";

const locationQuery = z.object({ cityId: addressId.optional() });

export async function worldRoutes(app: FastifyInstance, opts: { world: WorldService }) {
  app.get("/servers", async () => ({ items: await opts.world.servers() }));
  app.get("/cities", async () => ({ items: await opts.world.cities() }));
  app.get("/locations", async (request) => ({ items: await opts.world.locations(locationQuery.parse(request.query).cityId) }));
  app.get("/locations/:id", async (request) => opts.world.location(idParam.parse(request.params).id));
}
