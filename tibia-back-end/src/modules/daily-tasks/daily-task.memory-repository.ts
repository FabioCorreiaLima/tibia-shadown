import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { DailyTaskDefinition, DailyTaskKind, DailyTaskProgress, DailyTaskRepository } from "./daily-task.repository.js";

/** The tasks the migration adds, so tests and the local server see the same list. */
export const DEFAULT_DAILY_TASKS: DailyTaskDefinition[] = [
  { key: "hunt_50", title: "Caça do dia", description: "Derrote 50 monstros em qualquer fase.", kind: "kills", target: 50, minLevel: 1, rewardGems: 5 },
  { key: "hunt_150", title: "Caçador experiente", description: "Derrote 150 monstros em qualquer fase.", kind: "kills", target: 150, minLevel: 20, rewardGems: 10 },
  { key: "hunt_400", title: "Limpeza da região", description: "Derrote 400 monstros em qualquer fase.", kind: "kills", target: 400, minLevel: 50, rewardGems: 15 },
  { key: "clear_1", title: "Primeira vitória", description: "Vença o chefe de uma fase.", kind: "clears", target: 1, minLevel: 1, rewardGems: 5 },
  { key: "clear_3", title: "Três vitórias", description: "Vença o chefe de fases três vezes.", kind: "clears", target: 3, minLevel: 10, rewardGems: 12 },
  { key: "clear_5", title: "Campeão do dia", description: "Vença o chefe de fases cinco vezes.", kind: "clears", target: 5, minLevel: 40, rewardGems: 18 },
  { key: "runs_2", title: "Explorador", description: "Termine duas caçadas, vencendo ou não.", kind: "runs", target: 2, minLevel: 1, rewardGems: 4 },
  { key: "runs_5", title: "Persistente", description: "Termine cinco caçadas, vencendo ou não.", kind: "runs", target: 5, minLevel: 15, rewardGems: 8 },
];

/** In-memory version for tests. */
export class InMemoryDailyTaskRepository implements DailyTaskRepository, Snapshottable {
  private readonly days = new Map<string, DailyTaskProgress[]>();

  constructor(private readonly tasks: DailyTaskDefinition[] = DEFAULT_DAILY_TASKS) {}

  snapshot() {
    return snapshotOf(this.days);
  }

  async definitions() {
    return this.tasks.map((t) => ({ ...t }));
  }

  async day(playerId: number, day: string) {
    return (this.days.get(`${playerId}:${day}`) ?? []).map((p) => ({ ...p }));
  }

  async draw(playerId: number, day: string, keys: string[]) {
    const id = `${playerId}:${day}`;
    if (!this.days.has(id)) this.days.set(id, keys.map((key) => ({ key, progress: 0, claimed: false })));
  }

  async addProgress(playerId: number, day: string, kind: DailyTaskKind, amount: number) {
    for (const p of this.days.get(`${playerId}:${day}`) ?? []) {
      const task = this.tasks.find((t) => t.key === p.key);
      if (task && task.kind === kind && !p.claimed) p.progress = Math.min(task.target, p.progress + amount);
    }
  }

  async claim(playerId: number, day: string, key: string) {
    const p = (this.days.get(`${playerId}:${day}`) ?? []).find((x) => x.key === key);
    const task = this.tasks.find((t) => t.key === key);
    if (!p || !task || p.claimed || p.progress < task.target) return false;
    p.claimed = true;
    return true;
  }
}
