import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { LevelRange, RankingRepository } from "./ranking.repository.js";

interface Bracket extends LevelRange {
  key: string;
  title: string;
}

/** Level ranges of the ranking, so new characters compete with characters near their level. */
export const RANKING_BRACKETS: readonly Bracket[] = [
  { key: "todos", title: "Todos", min: 1, max: null },
  { key: "1-9", title: "Níveis 1 a 9", min: 1, max: 9 },
  { key: "10-29", title: "Níveis 10 a 29", min: 10, max: 29 },
  { key: "30-59", title: "Níveis 30 a 59", min: 30, max: 59 },
  { key: "60+", title: "Nível 60 ou mais", min: 60, max: null },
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
