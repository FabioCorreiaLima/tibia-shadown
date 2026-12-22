import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { LevelRange, RankingRepository } from "./ranking.repository.js";

interface Bracket extends LevelRange {
  key: string;
  title: string;
}

/**
 * Level ranges of the ranking and of ranked duels, so characters compete with
 * others near their level. From 50 on they are those of the chests' items.
 */
export const RANKING_BRACKETS: readonly Bracket[] = [
  { key: "todos", title: "Todos", min: 1, max: null },
  { key: "1-9", title: "Níveis 1 a 9", min: 1, max: 9 },
  { key: "10-29", title: "Níveis 10 a 29", min: 10, max: 29 },
  { key: "30-49", title: "Níveis 30 a 49", min: 30, max: 49 },
  { key: "50-100", title: "Níveis 50 a 100", min: 50, max: 100 },
  { key: "101-200", title: "Níveis 101 a 200", min: 101, max: 200 },
  { key: "201-300", title: "Níveis 201 a 300", min: 201, max: 300 },
  { key: "301-400", title: "Níveis 301 a 400", min: 301, max: null },
];

const bracket = (key: string) => {
  const found = RANKING_BRACKETS.find((b) => b.key === key);
  if (!found) throw new AppError("Unknown level range", 404, "BRACKET_NOT_FOUND");
  return found;
};

/** The level range a level belongs to (never "todos"). */
export const bracketOfLevel = (level: number) =>
  RANKING_BRACKETS.slice(1).find((b) => level >= b.min && (b.max === null || level <= b.max)) ?? RANKING_BRACKETS[1]!;

export class RankingService {
  constructor(private readonly ranking: RankingRepository, private readonly players: PlayerService) {}

  async list(key: string, page: number, pageSize: number) {
    const b = bracket(key);
    const { items, total } = await this.ranking.list(b, pageSize, (page - 1) * pageSize);
    return { brackets: RANKING_BRACKETS, bracket: b.key, items, page, pageSize, total };
  }

  /** Where the character stands in their own level range and among everyone. */
  async mine(accountId: number, playerId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    const own = bracketOfLevel(player.level);
    return {
      bracket: own.key,
      position: await this.ranking.positionOf(playerId, own),
      overall: await this.ranking.positionOf(playerId, RANKING_BRACKETS[0]!),
    };
  }
}
