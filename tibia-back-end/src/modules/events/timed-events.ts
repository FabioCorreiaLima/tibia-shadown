import { GAME_DAY_OFFSET_HOURS, DAY_MS, HOUR_MS } from "../../shared/game-day.js";

/**
 * Events with a fixed time, worked out from the clock alone (no table).
 * Times are in Brasília time, which has no daylight saving: UTC-3 all year.
 */
const EVENT_TIMEZONE = "America/Sao_Paulo";

export interface TimedEvent {
  key: string;
  title: string;
  description: string;
  /** Days of the week it runs, 0 = Sunday … 6 = Saturday, in Brasília time. */
  days: readonly number[];
  /** Start and end hour in Brasília time; the end hour is not included. */
  startHour: number;
  endHour: number;
  /** Multiplies the experience of a stage run finished during the event. */
  experienceMultiplier?: number;
  /** Multiplies the gold of a stage run finished during the event. */
  goldMultiplier?: number;
}

const EVERY_DAY = [0, 1, 2, 3, 4, 5, 6] as const;

export const TIMED_EVENTS: readonly TimedEvent[] = [
  {
    key: "hora_dourada",
    title: "Hora dourada",
    description: "Caçadas dão 50% a mais de experiência.",
    days: EVERY_DAY,
    startHour: 20,
    endHour: 21,
    experienceMultiplier: 1.5,
  },
  {
    key: "chuva_de_ouro",
    title: "Chuva de ouro",
    description: "Caçadas dão 50% a mais de ouro.",
    days: [0, 6],
    startHour: 14,
    endHour: 17,
    goldMultiplier: 1.5,
  },
  {
    key: "invasao_meio_dia",
    title: "Invasão da cidade",
    description: "Limpe a praça e vença o chefe no portal. Quem lutar ganha ouro e gemas.",
    days: EVERY_DAY,
    startHour: 12,
    endHour: 13,
  },
  {
    key: "invasao_noite",
    title: "Invasão da cidade",
    description: "Limpe a praça e vença o chefe no portal. Quem lutar ganha ouro e gemas.",
    days: EVERY_DAY,
    startHour: 21,
    endHour: 22,
  },
];


/** Brasília day of the week and hour for a UTC moment. */
function local(ms: number) {
  const shifted = new Date(ms + GAME_DAY_OFFSET_HOURS * HOUR_MS);
  return { day: shifted.getUTCDay(), hour: shifted.getUTCHours(), midnight: ms - (((ms + GAME_DAY_OFFSET_HOURS * HOUR_MS) % DAY_MS) + DAY_MS) % DAY_MS };
}

interface EventWindow {
  key: string;
  title: string;
  description: string;
  startsAt: Date;
  endsAt: Date;
}

const windowOf = (e: TimedEvent, midnight: number): EventWindow => ({
  key: e.key,
  title: e.title,
  description: e.description,
  startsAt: new Date(midnight + e.startHour * HOUR_MS),
  endsAt: new Date(midnight + e.endHour * HOUR_MS),
});

/** Events running at this moment. */
export function activeEvents(now: number, events: readonly TimedEvent[] = TIMED_EVENTS): EventWindow[] {
  const { day, hour, midnight } = local(now);
  return events.filter((e) => e.days.includes(day) && hour >= e.startHour && hour < e.endHour).map((e) => windowOf(e, midnight));
}

/** The next start of each event that is not running now, soonest first. */
export function upcomingEvents(now: number, events: readonly TimedEvent[] = TIMED_EVENTS): EventWindow[] {
  const { midnight } = local(now);
  const next: EventWindow[] = [];
  for (const e of events) {
    for (let d = 0; d < 8; d++) {
      const dayStart = midnight + d * DAY_MS;
      const w = windowOf(e, dayStart);
      if (e.days.includes(local(dayStart).day) && w.startsAt.getTime() > now) {
        next.push(w);
        break;
      }
    }
  }
  return next.sort((a, b) => a.startsAt.getTime() - b.startsAt.getTime());
}

const WEEKDAYS = ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"];
const hh = (ms: number) => `${String(local(ms).hour).padStart(2, "0")}:00`;

/** A short pt-BR line for the town banner, in Brasília time. */
function whenText(w: EventWindow, now: number): string {
  const start = w.startsAt.getTime();
  if (start <= now) return `até ${hh(w.endsAt.getTime())}`;
  const days = Math.round((local(start).midnight - local(now).midnight) / DAY_MS);
  const day = days === 0 ? "hoje" : days === 1 ? "amanhã" : WEEKDAYS[local(start).day];
  return `${day} às ${hh(start)}`;
}

/** What the running events add to a stage run finished now. */
export function eventBonuses(now: number, events: readonly TimedEvent[] = TIMED_EVENTS) {
  const running = new Set(activeEvents(now, events).map((w) => w.key));
  let experienceMultiplier = 1;
  let goldMultiplier = 1;
  for (const e of events) {
    if (!running.has(e.key)) continue;
    experienceMultiplier *= e.experienceMultiplier ?? 1;
    goldMultiplier *= e.goldMultiplier ?? 1;
  }
  return { experienceMultiplier, goldMultiplier, events: [...running] };
}

/** The events running now and the next ones, as the game shows them. */
export function eventsView(now: number) {
  const withText = (w: EventWindow) => ({ ...w, when: whenText(w, now) });
  return { now: new Date(now), timezone: EVENT_TIMEZONE, active: activeEvents(now).map(withText), upcoming: upcomingEvents(now).map(withText) };
}
