import { assertUnlocked } from "../modules/players/unlock-rules.js";
import { AppError } from "../shared/errors.js";
import type { Log } from "../shared/log.js";
import type { Session } from "./session.js";

/** Fights a ranked duel the challenged character accepted; throws an AppError when it can't happen. */
export type DuelRunner = (challengerId: number, opponentId: number) =>
  Promise<{ winnerId: number | null; challenger: { name: string }; opponent: { name: string } } & Record<string, unknown>>;

interface LobbyDeps {
  sessionOf: (playerId: number) => Session | undefined;
  /** Tells everyone in town. */
  announce: (text: string) => void;
  /** Null while duels are closed. */
  fight: DuelRunner | null;
  /** Can stand in a duel now: in town, not leaving, not already in one. */
  free: (s: Session | undefined) => s is Session;
  /** Takes both to the arena, where they fight it themselves. */
  arena: (challenger: Session, opponent: Session) => Promise<void>;
  inviteSeconds: number;
  now: () => number;
  log: Log;
}

/** The invites to ranked duels between characters in town, and their answers. */
export class DuelLobby {
  /** Open invites, by the character who was challenged. */
  private readonly invites = new Map<number, { from: number; arena: boolean; expiresAt: number }>();

  constructor(private readonly deps: LobbyDeps) {}

  /** Asks another character in town for a ranked duel. They have a few seconds to answer. */
  invite(s: Session, toId: number, arena = false) {
    const now = this.deps.now();
    if (!this.deps.fight) throw new AppError("Duels are not open", 503, "DUELS_CLOSED");
    if (toId === s.id) throw new AppError("You can't duel yourself", 422, "DUEL_SELF");
    if (!this.deps.free(s)) throw new AppError("You can only duel in town", 409, "DUEL_NOT_FREE");
    assertUnlocked(s, "duel");
    if (!s.duelInvites.hit(now)) return;
    const target = this.deps.sessionOf(toId);
    const open = this.invites.get(toId);
    if (!this.deps.free(target) || (open && open.expiresAt > now)) {
      s.conn.send({ t: "duel_declined", by: toId, name: target?.name ?? "", reason: "busy" });
      return;
    }
    // One open invite per challenger: a new one replaces the old.
    this.cancelFrom(s.id);
    const expiresAt = now + this.deps.inviteSeconds * 1000;
    this.invites.set(toId, { from: s.id, arena, expiresAt });
    target.conn.send({ t: "duel_invited", from: s.id, name: s.name, level: s.level, arena, expiresAt });
    s.conn.send({ t: "duel_sent", to: toId, name: target.name, expiresAt });
  }

  /** The challenged character's answer. On a yes they go to the arena, or the server fights the duel and tells both. */
  async answer(s: Session, fromId: number, accept: boolean) {
    const invite = this.invites.get(s.id);
    if (!invite || invite.from !== fromId || invite.expiresAt <= this.deps.now()) {
      throw new AppError("This invite is no longer open", 409, "DUEL_EXPIRED");
    }
    this.invites.delete(s.id);
    const challenger = this.deps.sessionOf(fromId);
    if (!challenger) throw new AppError("The other character left", 409, "DUEL_EXPIRED");
    if (!accept) {
      challenger.conn.send({ t: "duel_declined", by: s.id, name: s.name, reason: "declined" });
      return;
    }
    if (!this.deps.fight || !this.deps.free(challenger) || !this.deps.free(s)) return this.refuseBoth(challenger, s, "busy");
    if (invite.arena) {
      try {
        await this.deps.arena(challenger, s);
      } catch (err) {
        this.refuseBoth(challenger, s, this.reasonOf(err));
      }
      return;
    }
    challenger.dueling = true;
    s.dueling = true;
    try {
      const duel = await this.deps.fight(fromId, s.id);
      for (const side of [challenger, s]) side.conn.send({ t: "duel_result", duel });
      const names = [duel.challenger.name, duel.opponent.name] as const;
      const [winner, loser] = duel.winnerId === s.id ? [names[1], names[0]] : names;
      this.deps.announce(duel.winnerId === null
        ? `${names[0]} e ${names[1]} empataram num duelo ranqueado.`
        : `${winner} venceu ${loser} num duelo ranqueado.`);
    } catch (err) {
      this.refuseBoth(challenger, s, this.reasonOf(err));
    } finally {
      challenger.dueling = false;
      s.dueling = false;
    }
  }

  /** What to tell the players; anything unexpected goes to the log. */
  private reasonOf(err: unknown) {
    if (err instanceof AppError) return err.code;
    this.deps.log.error({ err }, "duel failed");
    return "SERVER_ERROR";
  }

  private refuseBoth(challenger: Session, opponent: Session, reason: string) {
    challenger.conn.send({ t: "duel_declined", by: opponent.id, name: opponent.name, reason });
    opponent.conn.send({ t: "duel_declined", by: challenger.id, name: challenger.name, reason });
  }

  /** Ends the invites nobody answered in time. */
  expire() {
    const now = this.deps.now();
    for (const [to, invite] of this.invites) if (invite.expiresAt <= now) this.end(to, invite.from, "expired");
  }

  /** A character who leaves takes their invites with them. */
  drop(playerId: number) {
    const received = this.invites.get(playerId);
    if (received) this.end(playerId, received.from, "left");
    this.cancelFrom(playerId);
  }

  private cancelFrom(challengerId: number) {
    for (const [to, invite] of this.invites) {
      if (invite.from !== challengerId) continue;
      this.invites.delete(to);
      this.deps.sessionOf(to)?.conn.send({ t: "duel_cancel", from: challengerId });
    }
  }

  private end(to: number, from: number, reason: "expired" | "left") {
    this.invites.delete(to);
    const target = this.deps.sessionOf(to);
    this.deps.sessionOf(from)?.conn.send({ t: "duel_declined", by: to, name: target?.name ?? "", reason });
    target?.conn.send({ t: "duel_cancel", from });
  }
}
