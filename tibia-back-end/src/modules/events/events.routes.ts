import type { FastifyInstance } from "fastify";
import { eventsView } from "./timed-events.js";

/** Public: which timed events are running and when the next ones start. */
export async function eventRoutes(app: FastifyInstance, opts: { clock?: () => number }) {
  const clock = opts.clock ?? Date.now;
  app.get("/events", async () => eventsView(clock()));
}
