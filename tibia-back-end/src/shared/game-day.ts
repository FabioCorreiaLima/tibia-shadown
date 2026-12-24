export const HOUR_MS = 3_600_000;
export const DAY_MS = 24 * HOUR_MS;

/** The game's day turns at midnight in Brasília (UTC-3, no daylight saving). */
export const GAME_DAY_OFFSET_HOURS = -3;

/** The day (YYYY-MM-DD) in the game's time zone at `now` (ms). */
export function gameDay(now: number): string {
  return new Date(now + GAME_DAY_OFFSET_HOURS * HOUR_MS).toISOString().slice(0, 10);
}

/** When the day after `now` starts, as a UTC Date. */
export function nextGameDay(now: number): Date {
  const start = Date.parse(`${gameDay(now)}T00:00:00Z`) - GAME_DAY_OFFSET_HOURS * HOUR_MS;
  return new Date(start + DAY_MS);
}

/** When the day of `now` started, as a UTC Date. */
export function gameDayStart(now: number): Date {
  return new Date(nextGameDay(now).getTime() - DAY_MS);
}
