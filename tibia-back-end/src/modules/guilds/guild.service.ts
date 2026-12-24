import type { UnitOfWork } from "../../database/unit-of-work.js";
import { AppError } from "../../shared/errors.js";
import { cleanLine, NAME_LETTERS, tidyName } from "../../shared/text.js";
import type { GemService } from "../gems/gem.service.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import { assertUnlocked } from "../players/unlock-rules.js";
import type { GuildRepository } from "./guild.repository.js";

export const GUILD_RULES = {
  /** Gems to found a guild. */
  createCost: 20,
  maxMembers: 30,
  nameMin: 3,
  nameMax: 20,
  descriptionMax: 200,
} as const;

const TAKEN = { message: "This guild name is taken", code: "GUILD_NAME_TAKEN" };
const NAME = new RegExp(`^[${NAME_LETTERS}0-9 ]+$`);

/** Creating, joining and leaving guilds. Each step checks who the character is and their role. */
export class GuildService {
  /** Told when a character joins or leaves, so the online world can update its guild chat. */
  onMembershipChange: (playerId: number) => void = () => {};

  constructor(
    private readonly guilds: GuildRepository,
    private readonly players: PlayerService,
    private readonly gems: GemService,
    /** Founding takes the gems and creates the guild in one transaction; joining and leaving count its members in one. */
    private readonly uow: UnitOfWork,
  ) {}

  /** The guild of a character, for the online world. */
  membershipOf(playerId: number) {
    return this.guilds.membershipOf(playerId);
  }

  list(search: string) {
    return this.guilds.list(search);
  }

  async mine(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const membership = await this.guilds.membershipOf(playerId);
    if (!membership) {
      return { rules: GUILD_RULES, guild: null, role: null, members: [], requests: [], pendingRequest: await this.guilds.requestOf(playerId) };
    }
    const [guild, members, requests] = await Promise.all([
      this.guilds.find(membership.guildId),
      this.guilds.members(membership.guildId),
      membership.role === "leader" ? this.guilds.requests(membership.guildId) : Promise.resolve([]),
    ]);
    return { rules: GUILD_RULES, guild, role: membership.role, members, requests, pendingRequest: null };
  }

  async create(accountId: number, playerId: number, rawName: string, rawDescription: string) {
    const player = await this.players.getOwned(accountId, playerId);
    assertUnlocked(player, "guild");
    const name = tidyName(rawName);
    const description = cleanLine(rawDescription, GUILD_RULES.descriptionMax);
    if (name.length < GUILD_RULES.nameMin || name.length > GUILD_RULES.nameMax || !NAME.test(name)) {
      throw new AppError("The guild name must have 3 to 20 letters, numbers or spaces", 422, "GUILD_NAME_INVALID");
    }
    if (await this.guilds.membershipOf(playerId)) throw new AppError("Leave your guild first", 409, "ALREADY_IN_GUILD");
    if (await this.guilds.nameTaken(name)) throw new AppError(TAKEN.message, 409, TAKEN.code);
    const ref = `guild:${playerId}:${Date.now()}`;
    // Taking the gems and creating the guild are one transaction: a taken name or a failure gives the gems back by itself.
    await this.uow.run(async () => {
      await this.gems.spend(playerId, GUILD_RULES.createCost, "guild_create", ref, "Founding a guild", TAKEN);
      const id = await this.guilds.create(this.asGuildPlayer(player), name, description, player.serverId ?? 1);
      if (id === null) throw new AppError(TAKEN.message, 409, TAKEN.code);
    });
    this.onMembershipChange(playerId);
    return this.mine(accountId, playerId);
  }

  async request(accountId: number, playerId: number, guildId: number) {
    const player = await this.players.getOwned(accountId, playerId);
    assertUnlocked(player, "guild");
    if (await this.guilds.membershipOf(playerId)) throw new AppError("Leave your guild first", 409, "ALREADY_IN_GUILD");
    const guild = await this.guilds.find(guildId);
    if (!guild) throw new AppError("Guild not found", 404, "GUILD_NOT_FOUND");
    if (guild.members >= GUILD_RULES.maxMembers) throw new AppError("This guild is full", 422, "GUILD_FULL");
    if (!(await this.guilds.addRequest(this.asGuildPlayer(player), guildId))) {
      throw new AppError("You already asked to join a guild", 409, "REQUEST_EXISTS");
    }
    return this.mine(accountId, playerId);
  }

  async cancelRequest(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const pending = await this.guilds.requestOf(playerId);
    if (pending) await this.guilds.removeRequest(pending.id);
    return this.mine(accountId, playerId);
  }

  async answer(accountId: number, playerId: number, requestId: number, accept: boolean) {
    const guildId = await this.leaderGuild(accountId, playerId);
    const request = await this.guilds.findRequest(requestId);
    if (!request || request.guildId !== guildId) throw new AppError("Request not found", 404, "REQUEST_NOT_FOUND");
    if (accept) {
      await this.uow.run(async () => {
        // Locked, so two answers at once can't both take the last place.
        await this.guilds.lock(guildId);
        await this.assertLeads(guildId, playerId);
        const guild = await this.guilds.find(guildId);
        if (!guild) throw new AppError("Guild not found", 404, "GUILD_NOT_FOUND");
        if (guild.members >= GUILD_RULES.maxMembers) throw new AppError("This guild is full", 422, "GUILD_FULL");
        if (!(await this.guilds.accept(requestId, playerId))) {
          throw new AppError("That character joined another guild", 409, "ALREADY_IN_GUILD");
        }
      });
      this.onMembershipChange(request.playerId);
    } else {
      await this.guilds.removeRequest(requestId);
    }
    return this.mine(accountId, playerId);
  }

  async leave(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const membership = await this.guilds.membershipOf(playerId);
    if (!membership) throw notInGuild();
    await this.uow.run(async () => {
      await this.guilds.lock(membership.guildId);
      await this.takeOut(membership.guildId, playerId, playerId, "leave", notInGuild);
    });
    this.onMembershipChange(playerId);
    return this.mine(accountId, playerId);
  }

  async remove(accountId: number, playerId: number, memberId: number) {
    const guildId = await this.leaderGuild(accountId, playerId);
    if (memberId === playerId) throw new AppError("Use leave to leave your own guild", 422, "CANNOT_REMOVE_SELF");
    await this.uow.run(async () => {
      await this.guilds.lock(guildId);
      await this.assertLeads(guildId, playerId);
      await this.takeOut(guildId, memberId, playerId, "kick", () => new AppError("Member not found", 404, "MEMBER_NOT_FOUND"));
    });
    this.onMembershipChange(memberId);
    return this.mine(accountId, playerId);
  }

  /**
   * Call with the guild locked, so two members leaving at once still leave it
   * with a leader, or closed. Whoever already left may be in another guild by
   * now, and must stay there.
   */
  private async takeOut(guildId: number, memberId: number, byPlayerId: number, action: "leave" | "kick", missing: () => AppError) {
    if ((await this.guilds.membershipOf(memberId))?.guildId !== guildId) throw missing();
    await this.guilds.leave(memberId, byPlayerId, action);
  }

  private async leaderGuild(accountId: number, playerId: number) {
    await this.players.getOwned(accountId, playerId);
    const membership = await this.guilds.membershipOf(playerId);
    if (!membership || membership.role !== "leader") throw notLeader();
    return membership.guildId;
  }

  /** Asked again with the guild locked: the lead may have passed on meanwhile. */
  private async assertLeads(guildId: number, playerId: number) {
    const membership = await this.guilds.membershipOf(playerId);
    if (membership?.guildId !== guildId || membership.role !== "leader") throw notLeader();
  }

  private asGuildPlayer(p: Player) {
    return { id: p.id, name: p.name, level: p.level, vocation: p.vocationName };
  }
}

const notInGuild = () => new AppError("You are not in a guild", 409, "NO_GUILD");
const notLeader = () => new AppError("Only the guild leader can do this", 403, "NOT_GUILD_LEADER");
