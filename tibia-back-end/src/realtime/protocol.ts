import { z } from "zod";
import type { LootPlan } from "../modules/inventory/player-items.service.js";

/**
 * Messages the game sends over the socket. Every message is a small JSON
 * object with a "t" field naming its kind. Anything that does not match one
 * of these shapes is refused.
 */
const finite = z.number().finite();

export const clientMessage = z.discriminatedUnion("t", [
  z.object({ t: z.literal("hello"), token: z.string().min(10).max(2048), playerId: z.number().int().positive() }).strict(),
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
  z.object({ t: z.literal("enter_stage"), stageId: z.string().min(1).max(64), danger: z.number().int().min(0).max(20).default(0) }).strict(),
  z.object({ t: z.literal("leave_stage") }).strict(),
  z.object({
    t: z.literal("stage_result"),
    cleared: z.boolean(),
    kills: z.number().int().min(0).max(1_000_000),
  }).strict(),
  z.object({ t: z.literal("revive") }).strict(),
  z.object({ t: z.literal("portal_countdown"), stageId: z.string().min(1).max(64) }).strict(),
  z.object({ t: z.literal("portal_cancel") }).strict(),
  z.object({ t: z.literal("raid_hit"), id: z.number().int().positive() }).strict(),
  z.object({ t: z.literal("duel_invite"), to: z.number().int().positive() }).strict(),
  z.object({ t: z.literal("duel_answer"), from: z.number().int().positive(), accept: z.boolean() }).strict(),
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
  | { t: "stage_entered"; stageId: string; danger: number; loot: LootPlan | null }
  | { t: "stage_left"; room: string; x: number; y: number }
  | { t: "stage_recorded"; stageId: string; cleared: boolean; timeSeconds: number; score: number; kills: number;
      gemsGained: number; gems: number;
      goldGained: number; gold: number | null;
      experienceGained: number; level: number; experience: number; levelsGained: number; dailyBossGems: number; events: string[];
      /** What the hunt earned, how many drops didn't fit, and the bag after it, all from the server. */
      loot: unknown[]; lootLost: number; items: unknown; gear: unknown }
  | { t: "revived"; gems: number; spent: number }
  | { t: "portal_countdown"; id: number; name: string; stageId: string; seconds: number }
  | { t: "portal_cancel"; id: number }
  | { t: "raid_state"; active: boolean; endsAt: number | null; invaders: { id: number; x: number; y: number; hp: number; max: number; boss?: string }[] }
  | { t: "raid_start"; endsAt: number | null; count: number }
  | { t: "raid_end"; won: boolean }
  | { t: "raid_reward"; gold: number; gems: number; goldBalance: number | null; gemsBalance: number | null; gear?: unknown }
  | { t: "duel_invited"; from: number; name: string; level: number; expiresAt: number }
  | { t: "duel_sent"; to: number; name: string; expiresAt: number }
  | { t: "duel_declined"; by: number; name: string; reason: string }
  | { t: "duel_cancel"; from: number }
  | { t: "duel_result"; duel: unknown }
  | { t: "error"; code: string; message: string }
  | { t: "pong"; at?: number; serverTime: number };
