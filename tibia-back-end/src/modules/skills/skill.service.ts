import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import { nextCost, SKILLS, skillPercent, SKILL_RULES, stepsOf, type Skill } from "./skill-rules.js";
import type { SkillRepository } from "./skill.repository.js";

/** The training points of each character and what they were spent on. */
export class SkillService {
  constructor(
    private readonly skills: SkillRepository,
    private readonly players: PlayerService,
    /** Paying the points and raising the skill are one transaction. */
    private readonly uow: UnitOfWork,
  ) {}

  async status(accountId: number, playerId: number) {
    return this.statusOf(await this.players.getOwned(accountId, playerId));
  }

  /** The same for other services (ownership already checked). */
  async statusOf(player: Player) {
    return viewOf(player, await this.skills.points(player.id));
  }

  /** Spends points on the next step of a skill. */
  async train(accountId: number, playerId: number, skill: Skill) {
    return this.uow.run(async () => {
      const player = await this.players.lockOwned(accountId, playerId);
      const value = valueOf(player, skill);
      const cost = nextCost(value);
      if (cost === null) throw new AppError("This skill is already at the top", 409, "SKILL_MAX");
      const next = SKILL_RULES.start + stepsOf(value) + 1;
      if (!(await this.skills.train(playerId, skill, next, cost))) {
        throw new AppError(`The next step costs ${cost} training points`, 422, "NOT_ENOUGH_TRAINING");
      }
      return viewOf({ ...player, [skill === "attack" ? "skillAttack" : "skillDefense"]: next }, await this.skills.points(playerId));
    });
  }

  /** Gives points the server worked out; inside the transaction of who earned them. */
  async reward(playerId: number, amount: number) {
    const gained = Math.max(0, Math.floor(amount));
    return { gained, points: gained > 0 ? await this.skills.add(playerId, gained) : await this.skills.points(playerId) };
  }
}

const valueOf = (player: Pick<Player, "skillAttack" | "skillDefense">, skill: Skill) =>
  skill === "attack" ? player.skillAttack : player.skillDefense;

function viewOf(player: Player, points: number) {
  return {
    points,
    skills: SKILLS.map((skill) => {
      const value = valueOf(player, skill);
      const step = stepsOf(value);
      return {
        skill, step, steps: SKILL_RULES.steps, percent: skillPercent(skill, value),
        /** Both null at the top. */
        cost: nextCost(value),
        nextPercent: step < SKILL_RULES.steps ? skillPercent(skill, SKILL_RULES.start + step + 1) : null,
      };
    }),
  };
}
