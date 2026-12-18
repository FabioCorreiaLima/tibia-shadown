import type { DailyCreature, DailyCreatureRepository } from "./daily-creature.repository.js";

/** The creatures the migration adds, so tests and the local server see the same list. */
export const DEFAULT_DAILY_CREATURES: DailyCreature[] = [
  { family: "poisonslime", name: "Gosmas", description: "Todas as gosmas deixam experiência em dobro hoje.", experienceMultiplier: 2 },
  { family: "bushmage", name: "Arbustos magos", description: "Os arbustos que lançam magias deixam experiência em dobro hoje.", experienceMultiplier: 2 },
  { family: "bushsniper", name: "Arbustos atiradores", description: "Os arbustos que atiram espinhos deixam experiência em dobro hoje.", experienceMultiplier: 2 },
  { family: "firesprite", name: "Fogos-fátuos", description: "Os pequenos espíritos de chama deixam experiência em dobro hoje.", experienceMultiplier: 2 },
  { family: "electricsprite", name: "Espíritos elementais", description: "Os espíritos dos elementos deixam experiência em dobro hoje.", experienceMultiplier: 2 },
  { family: "skeleton", name: "Esqueletos", description: "Os esqueletos deixam experiência em dobro hoje.", experienceMultiplier: 2 },
];

export class InMemoryDailyCreatureRepository implements DailyCreatureRepository {
  constructor(private readonly creatures: DailyCreature[] = DEFAULT_DAILY_CREATURES) {}

  async list() {
    return this.creatures.map((c) => ({ ...c }));
  }
}
