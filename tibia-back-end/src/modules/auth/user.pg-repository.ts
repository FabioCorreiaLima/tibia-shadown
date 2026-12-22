import type { Queryable } from "../../database/pool.js";
import type { Transaction } from "../../database/unit-of-work.js";
import type { NewUser, UserRecord } from "./auth.types.js";
import type { UserRepository } from "./user.repository.js";

const SELECT_USER = `
  select u.id, u.email, u.password, u.first_name, u.is_active, u.ban_until, u.ban_reason,
         a.id as account_id
    from home_customuser u
    left join home_account a on a.user_id = u.id`;

interface UserRow {
  id: number;
  email: string;
  password: string;
  first_name: string;
  is_active: boolean;
  ban_until: Date | null;
  ban_reason: string | null;
  account_id: number | null;
}

function toRecord(row: UserRow): UserRecord {
  return {
    id: row.id,
    email: row.email,
    passwordHash: row.password,
    firstName: row.first_name,
    isActive: row.is_active,
    banUntil: row.ban_until,
    banReason: row.ban_reason,
    accountId: row.account_id,
  };
}

export class PgUserRepository implements UserRepository {
  constructor(private readonly db: Queryable) {}

  async findByEmail(email: string): Promise<UserRecord | null> {
    const { rows } = await this.db.query<UserRow>(`${SELECT_USER} where lower(u.email) = lower($1) limit 1`, [email]);
    return rows[0] ? toRecord(rows[0]) : null;
  }

  async findById(id: number): Promise<UserRecord | null> {
    const { rows } = await this.db.query<UserRow>(`${SELECT_USER} where u.id = $1`, [id]);
    return rows[0] ? toRecord(rows[0]) : null;
  }

  async emailOfAccount(accountId: number): Promise<string | null> {
    const { rows } = await this.db.query<{ email: string }>(
      `select u.email from home_account a join home_customuser u on u.id = a.user_id where a.id = $1`, [accountId]);
    return rows[0]?.email ?? null;
  }

  async createUser(user: NewUser, tx: Transaction): Promise<number> {
    const { rows } = await (tx ?? this.db).query<{ id: number }>(
      `insert into home_customuser
         (password, last_login, is_superuser, first_name, last_name, is_staff, is_active, date_joined, email)
       values ($1, null, false, $2, '', false, true, now(), $3)
       returning id`,
      [user.passwordHash, user.firstName, user.email],
    );
    return rows[0]!.id;
  }

  async createAccount(userId: number, tx: Transaction): Promise<number> {
    // Same starting values the site gives a new account.
    const { rows } = await (tx ?? this.db).query<{ id: number }>(
      `insert into home_account
         (vip_time, lastday, account_type, coins, coins_transferable, tournament_coins, creation, recruiter,
          user_id, country_code, phone_number, state_code, notify_on_player_attack, notify_on_pve_end,
          phone_verified_at, verification_code)
       values (null, 0, 1, 0, 0, 0, extract(epoch from now())::int, 0,
               $1, '', '', '', false, false, null, '')
       returning id`,
      [userId],
    );
    return rows[0]!.id;
  }

  async touchLastLogin(userId: number): Promise<void> {
    await this.db.query(`update home_customuser set last_login = now() where id = $1`, [userId]);
  }

  async updatePassword(userId: number, passwordHash: string, tx: Transaction): Promise<void> {
    await (tx ?? this.db).query(`update home_customuser set password = $2 where id = $1`, [userId, passwordHash]);
  }
}
