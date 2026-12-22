import type { Player } from "./player.types.js";

/**
 * Game masters: accounts that test the game. The list of e-mails lives in the
 * server's settings (GM_EMAILS), never in the repository or in the database.
 */
export interface GmList {
  isGm(accountId: number): Promise<boolean>;
}

/** The level a GM's characters play at: every stage, spell, talent and item opens. */
export const GM_LEVEL = 200;

export class EmailGmList implements GmList {
  private readonly emails: Set<string>;
  /** An account's e-mail doesn't change in the game, so each is read once. */
  private readonly known = new Map<number, boolean>();

  constructor(emails: readonly string[], private readonly emailOf: (accountId: number) => Promise<string | null>) {
    this.emails = new Set(emails.map((e) => e.trim().toLowerCase()).filter(Boolean));
  }

  async isGm(accountId: number): Promise<boolean> {
    if (this.emails.size === 0) return false;
    let gm = this.known.get(accountId);
    if (gm === undefined) {
      const email = await this.emailOf(accountId);
      if (email === null) return false;
      gm = this.emails.has(email.trim().toLowerCase());
      this.known.set(accountId, gm);
    }
    return gm;
  }
}

/** The character as the game sees it when a GM plays. Its row keeps the real level. */
export function asGm(player: Player): Player {
  return { ...player, isGm: true, level: Math.max(player.level, GM_LEVEL) };
}
