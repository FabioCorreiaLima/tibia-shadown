import type { Queryable } from "../../database/pool.js";
import { GM_ACCOUNT_TYPE } from "../players/gm.js";
import type { ActiveBan, BanRepository, BanTarget, NewBan } from "./ban.repository.js";

/** The most bans shown at once, newest end first. */
const LONGEST_LIST = 200;

export class PgBanRepository implements BanRepository {
  constructor(private readonly db: Queryable) {}

  async findTarget(characterName: string): Promise<BanTarget | null> {
    const { rows } = await this.db.query<BanTarget>(
      `select u.id as "userId", a.id as "accountId", p.name as "characterName", a.account_type = $2 as "isGm", u.last_address as "lastAddress"
         from home_player p join home_account a on a.id = p.account_id join home_customuser u on u.id = a.user_id
        where lower(p.name) = lower($1)`,
      [characterName, GM_ACCOUNT_TYPE],
    );
    return rows[0] ?? null;
  }

  async ban(userId: number, ban: NewBan): Promise<void> {
    await this.db.query(
      `update home_customuser set ban_until = $2, ban_reason = $3, ban_address = $4, ban_address_until = $5 where id = $1`,
      [userId, ban.until, ban.reason, ban.address, ban.addressUntil],
    );
  }

  async lift(userId: number): Promise<boolean> {
    const { rowCount } = await this.db.query(
      `update home_customuser set ban_until = null, ban_reason = null, ban_address = null, ban_address_until = null
        where id = $1 and ban_until is not null`, [userId],
    );
    return rowCount === 1;
  }

  async listActive(now: Date): Promise<ActiveBan[]> {
    const { rows } = await this.db.query<ActiveBan>(
      `select u.id as "userId", array(
                select p.name::text from home_player p join home_account a on a.id = p.account_id where a.user_id = u.id order by p.id
              ) as characters,
              u.ban_until as until, u.ban_reason as reason,
              case when u.ban_address_until > $1 then u.ban_address_until end as "addressUntil"
         from home_customuser u where u.ban_until > $1 order by u.ban_until desc, u.id limit ${LONGEST_LIST}`, [now],
    );
    return rows;
  }

  async closedAddresses(now: Date): Promise<string[]> {
    const { rows } = await this.db.query<{ address: string }>(
      `select distinct ban_address as address from home_customuser
        where ban_address is not null and ban_until > $1 and ban_address_until > $1`, [now],
    );
    return rows.map((r) => r.address);
  }
}
