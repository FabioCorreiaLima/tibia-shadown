import type { GuildService } from "../modules/guilds/guild.service.js";
import { AppError } from "../shared/errors.js";
import type { Log } from "../shared/log.js";
import { cleanLine } from "../shared/text.js";
import type { ChatChannel, ServerMessage } from "./protocol.js";
import type { Session } from "./session.js";

interface ChatDeps {
  guilds: Pick<GuildService, "membershipOf"> | null;
  maxLength: number;
  isHere: (s: Session) => boolean;
  /** Everyone online, in any room. */
  everyone: () => Session[];
  inRoom: (room: string) => Session[];
  sendTo: (sessions: Session[], message: ServerMessage) => void;
  now: () => number;
  log: Log;
}

/** Who hears whom: the global chat of a room, and the guild chat, which reaches its members wherever they are. */
export class TownChat {
  constructor(private readonly deps: ChatDeps) {}

  say(s: Session, raw: string, channel: ChatChannel) {
    const text = cleanLine(raw, this.deps.maxLength);
    if (!text) return;
    if (channel === "guild" && !s.guild) throw new AppError("You are not in a guild", 409, "NO_GUILD");
    const at = this.deps.now();
    if (!s.chat.hit(at)) throw new AppError("Wait a moment before sending more messages", 429, "CHAT_TOO_FAST");
    this.deps.sendTo(this.listeners(s, channel), { t: "chat", channel, from: s.id, name: s.name, text, at });
  }

  private listeners(s: Session, channel: ChatChannel) {
    if (channel === "global") return this.deps.inRoom(s.room);
    return this.deps.everyone().filter((o) => o.guild?.id === s.guild!.id);
  }

  /** Looks up the character's guild and tells the game. */
  async loadGuild(s: Session) {
    let guild: Session["guild"] = null;
    try {
      const found = await this.deps.guilds?.membershipOf(s.id);
      if (found) guild = { id: found.guildId, name: found.name };
    } catch (err) {
      this.deps.log.error({ err, playerId: s.id }, "guild not loaded");
    }
    if (!this.deps.isHere(s)) return;
    s.guild = guild;
    s.conn.send({ t: "guild", guild: guild ? { name: guild.name } : null });
  }
}
