import { z } from "zod";
import { dangerLevel, fortuneSteps, gameKey, killCount, killsByMonster, rowId } from "../shared/http/fields.js";
import type { ArenaSpell } from "./arena-rules.js";
import type { StaminaView } from "../modules/stamina/stamina.service.js";
import type { LootPlan } from "../modules/inventory/loot.service.js";

/**
 * Messages the game sends over the socket. Every message is a small JSON
 * object with a "t" field naming its kind. Anything that does not match one
 * of these shapes is refused.
 */
const finite = z.number().finite();

export const clientMessage = z.discriminatedUnion("t", [
  z.object({ t: z.literal("hello"), token: z.string().min(10).max(2048), playerId: rowId }).strict(),
  z.object({
    t: z.literal("move"),
    x: finite,
    y: finite,
    dir: z.enum(["down", "up", "left", "right"]).default("down"),
    anim: z.enum(["idle", "walk"]).default("idle"),
  }).strict(),
  z.object({
    t: z.literal("chat"),
    text: z.string().min(1).max(500),
    channel: z.enum(["global", "guild"]).default("global"),
  }).strict(),
  z.object({ t: z.literal("enter_stage"), stageId: gameKey, danger: dangerLevel }).strict(),
  z.object({ t: z.literal("leave_stage") }).strict(),
  z.object({
    t: z.literal("stage_result"),
    cleared: z.boolean(),
    kills: killCount,
    fortune: fortuneSteps.default(0),
    monsters: killsByMonster.default({}),
  }).strict(),
  z.object({ t: z.literal("revive") }).strict(),
  z.object({ t: z.literal("raid_hit"), id: rowId }).strict(),
  z.object({ t: z.literal("raid_arena_enter") }).strict(),
  z.object({ t: z.literal("raid_arena_leave") }).strict(),
  z.object({ t: z.literal("duel_invite"), to: rowId, arena: z.boolean().default(false) }).strict(),
  z.object({ t: z.literal("duel_answer"), from: rowId, accept: z.boolean() }).strict(),
  z.object({ t: z.literal("arena_look"), on: z.boolean() }).strict(),
  z.object({ t: z.literal("arena_cast"), spell: z.string().min(1).max(64) }).strict(),
  z.object({ t: z.literal("arena_leave") }).strict(),
  z.object({ t: z.literal("ping"), at: finite.optional() }).strict(),
]);

export type ClientMessage = z.infer<typeof clientMessage>;
export type Direction = "down" | "up" | "left" | "right";
export type Anim = "idle" | "walk";
export type ChatChannel = "global" | "guild";

/** What other players see of someone in the same room. */
export interface PublicPlayer {
  id: number;
  name: string;
  vocation: string;
  /** Outfit worn (home_outfit key; "" for the adventurer's outfit). */
  outfit: string;
  level: number;
  x: number;
  y: number;
  dir: Direction;
  anim: Anim;
}

/** One side of an arena fight right now. */
export interface ArenaFighterState { x: number; y: number; dir: Direction; anim: Anim; hp: number; max: number; guard: boolean }

/** What happens in an arena fight; `by` and `on` are the sides, 1 or 2. */
export type ArenaEvent =
  | { t: "arena_cast"; by: 1 | 2; spell: string; kind: ArenaSpell["kind"]; x: number; y: number; tx: number; ty: number }
  | { t: "arena_hit"; on: 1 | 2; spell: string; amount: number; crit: boolean; left: number }
  | { t: "arena_heal"; on: 1 | 2; amount: number; left: number };

/** Messages the server sends back. */
export type ServerMessage =
  | { t: "welcome"; you: PublicPlayer; room: string; players: PublicPlayer[]; tickRate: number }
  | { t: "joined"; player: PublicPlayer }
  | { t: "outfit"; id: number; outfit: string }
  | { t: "left"; id: number }
  | { t: "state"; players: PublicPlayer[] }
  | { t: "chat"; channel: ChatChannel; from: number; name: string; text: string; at: number }
  | { t: "guild"; guild: { name: string } | null }
  | { t: "system"; text: string }
  | { t: "correction"; x: number; y: number }
  | { t: "stage_entered"; stageId: string; danger: number; loot: LootPlan | null; stamina: StaminaView }
  | { t: "stage_left"; room: string; x: number; y: number }
  | { t: "stage_recorded"; stageId: string; cleared: boolean; timeSeconds: number; score: number; kills: number;
      goldGained: number; gold: number | null;
      experienceGained: number; level: number; experience: number; levelsGained: number; dailyBossGold: number; events: string[];
      /** Training points gained and how many there are now. */
      training: { gained: number; points: number };
      /** What the hunt earned, how many drops didn't fit, and the bag after it, all from the server. */
      loot: unknown[]; lootLost: number; items: unknown; gear: unknown;
      /** What the item filter sold instead of carrying. */
      sold: { items: number; gold: number };
      /** Steps of the bestiary this hunt reached. */
      bestiary: unknown[] }
  | { t: "friend_news" }
  | { t: "revived"; gems: number; spent: number }
  | { t: "raid_state"; active: boolean; endsAt: number | null; invaders: { id: number; x: number; y: number; hp: number; max: number }[]; portal: { boss: string; x: number; y: number } | null }
  | { t: "raid_start"; endsAt: number | null; count: number }
  | { t: "raid_end"; won: boolean }
  /** Inside the boss's arena; `stamina` is null for who had already paid for this boss. */
  | { t: "raid_arena_entered"; id: number; boss: string; x: number; y: number; hp: number; max: number; endsAt: number | null;
      stamina: StaminaView | null; you: { x: number; y: number };
      map: { width: number; height: number; walls: ReadonlyArray<readonly [number, number, number, number]> } }
  /** Who hit which monster since the last tick, as [player, monster], for the room to see. */
  | { t: "raid_blows"; blows: [number, number][] }
  | { t: "raid_boss"; x: number; y: number; hp: number; max: number }
  | { t: "raid_reward"; gold: number; gems: number; goldBalance: number | null; gemsBalance: number | null; gear?: unknown }
  | { t: "duel_invited"; from: number; name: string; level: number; arena: boolean; expiresAt: number }
  | { t: "duel_sent"; to: number; name: string; expiresAt: number }
  | { t: "duel_declined"; by: number; name: string; reason: string }
  | { t: "duel_cancel"; from: number }
  | { t: "duel_result"; duel: unknown }
  | { t: "arena_waiting"; waiting: boolean }
  | { t: "arena_start"; you: 1 | 2; countdownMs: number; fightMs: number; walkSpeed: number;
      fighters: ({ id: number; name: string; level: number; vocation: string; outfit: string; spells: readonly ArenaSpell[] } & ArenaFighterState)[];
      map: { width: number; height: number; walls: ReadonlyArray<readonly [number, number, number, number]> } }
  | { t: "arena_state"; toStart: number; left: number; fighters: ArenaFighterState[] }
  | ArenaEvent
  /** `counted` is false when the fight didn't go to the season table; `duel` is what a ranked duel pays. */
  | { t: "arena_end"; winner: 1 | 2 | null; reason: "ko" | "time" | "left"; counted: boolean; duel: unknown }
  | { t: "error"; code: string; message: string }
  | { t: "pong"; at?: number; serverTime: number };
