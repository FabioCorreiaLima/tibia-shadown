import type { AppServices } from "../container.js";
import type { Log } from "../shared/log.js";
import { GameWorld } from "./game-world.js";

/**
 * The online world tied to the services: what it asks of them, and what they
 * tell it when a change made over HTTP has to show at once to who is online.
 */
export function createWorld(s: AppServices, log: Log, now?: () => number): GameWorld {
  const world = new GameWorld({
    stages: s.stages,
    guilds: s.guilds,
    raidPay: (...reward) => s.raidRewards.pay(...reward),
    // The boss of the invasion costs stamina, once per invasion.
    raidFee: {
      take: (who) => s.stamina.spend(who.accountId, who.id, "raidBoss"),
      giveBack: (who) => s.stamina.giveBack(who.accountId, who.id, "raidBoss"),
    },
    // A ranked duel is fought, saved and paid by the duel service; in the arena both fight it by hand.
    fightDuel: (a, b) => s.duels.fight(a, b),
    arenaDuels: s.duels,
    now,
    log,
  });
  // A new password ends every older login, here and in the online world.
  s.resets.onPasswordChanged = (userId, accountId) => {
    s.sessions.forget(userId);
    if (accountId !== null) world.signOut(accountId);
  };
  s.bans.onBan = (accountId) => world.ban(accountId);
  s.outfits.onChange = (playerId, outfit) => world.setOutfit(playerId, outfit);
  // Who trains or hunts offline disappears from the town until they come back.
  s.idleTraining.onChange = (playerId, away) => world.setAway(playerId, away);
  s.players.onLevel = (playerId, level) => world.setLevel(playerId, level);
  s.friends.isOnline = (playerId) => world.isOnline(playerId);
  s.friends.onNews = (playerId) => world.tellFriendNews(playerId);
  s.guilds.onMembershipChange = (playerId) => world.refreshGuild(playerId);
  return world;
}
