import { snapshotOf } from "../../database/snapshot.js";
import type { Snapshottable } from "../../database/unit-of-work.js";
import type { LeaderboardEntry, OpenStageRun, Stage, StageDanger, StageProgress, StageRepository, StageRunResult } from "./stage.repository.js";

/** In-memory version for tests. */
export class InMemoryStageRepository implements StageRepository, Snapshottable {
  readonly progress = new Map<string, StageProgress>();
  readonly runs = new Map<string, OpenStageRun>();
  readonly danger = new Map<string, number>();

  constructor(readonly stages: Stage[] = []) {}

  snapshot() {
    return snapshotOf(this.progress, this.runs, this.danger);
  }

  async openRun(run: OpenStageRun, staleBefore: Date): Promise<void> {
    for (const [id, r] of this.runs) {
      if (r.playerId === run.playerId || r.startedAt < staleBefore) this.runs.delete(id);
    }
    this.runs.set(run.id, run);
  }

  async takeRun(id: string): Promise<OpenStageRun | null> {
    const run = this.runs.get(id) ?? null;
    this.runs.delete(id);
    return run;
  }

  async dropRuns(playerId: number): Promise<void> {
    for (const [id, r] of this.runs) if (r.playerId === playerId) this.runs.delete(id);
  }

  async findRun(id: string): Promise<OpenStageRun | null> {
    return this.runs.get(id) ?? null;
  }

  async list(): Promise<Stage[]> {
    return [...this.stages].sort((a, b) => a.sortOrder - b.sortOrder);
  }

  async findById(id: string): Promise<Stage | null> {
    return this.stages.find((s) => s.id === id) ?? null;
  }

  async listProgress(playerId: number): Promise<StageProgress[]> {
    return [...this.progress.entries()].filter(([k]) => k.startsWith(`${playerId}:`)).map(([, v]) => v);
  }

  async recordRun(playerId: number, stageId: string, r: StageRunResult, danger: number): Promise<StageProgress> {
    const key = `${playerId}:${stageId}`;
    if (r.cleared) this.danger.set(key, Math.max(this.danger.get(key) ?? -1, danger));
    const old = this.progress.get(key);
    const time = r.cleared ? r.timeSeconds : null;
    const next: StageProgress = {
      stageId,
      runs: (old?.runs ?? 0) + 1,
      clears: (old?.clears ?? 0) + (r.cleared ? 1 : 0),
      bestTimeSeconds: old?.bestTimeSeconds == null ? time : time == null ? old.bestTimeSeconds : Math.min(old.bestTimeSeconds, time),
      bestScore: Math.max(old?.bestScore ?? 0, r.score),
      totalKills: (old?.totalKills ?? 0) + r.kills,
      lastPlayedAt: new Date(),
    };
    this.progress.set(key, next);
    return next;
  }

  async leaderboard(): Promise<LeaderboardEntry[]> {
    return [];
  }

  async listDanger(playerId: number): Promise<StageDanger[]> {
    return [...this.danger.entries()].filter(([k]) => k.startsWith(`${playerId}:`))
      .map(([k, bestCleared]) => ({ stageId: k.slice(k.indexOf(":") + 1), bestCleared }));
  }
}
