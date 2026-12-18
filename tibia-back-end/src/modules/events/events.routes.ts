import type { FastifyInstance } from "fastify";
import { activeEvents, EVENT_TIMEZONE, upcomingEvents, whenText, type EventWindow } from "./timed-events.js";

/** Public: which timed events are running and when the next ones start. */
export async function eventRoutes(app: FastifyInstance, opts: { clock?: () => number }) {
  const clock = opts.clock ?? Date.now;
  app.get("/events", async () => {
    const now = clock();
    const withText = (w: EventWindow) => ({ ...w, when: whenText(w, now) });
    return { now: new Date(now), timezone: EVENT_TIMEZONE, active: activeEvents(now).map(withText), upcoming: upcomingEvents(now).map(withText) };
  });
}
