import type { Db } from "../../database/pool.js";
import { NEW_PLAYER_DEFAULTS, STARTER_BAG_SLOTS } from "./player.defaults.js";
import type { PlayerRepository } from "./player.repository.js";
import type { NewPlayer, Player, PlayerProgress } from "./player.types.js";
import { starterKit } from "../inventory/bag.js";
import { GOLD_RULES } from "../gold/gold.service.js";
import { GM_ACCOUNT_TYPE } from "./gm.js";
import { writePlayerItems } from "../inventory/player-items.pg-repository.js";

const SELECT_PLAYER = `
  select p.id, p.account_id, p.name, p.level, p.experience, p.vocation_id, v.name as vocation_name,
         p.health, p.healthmax, p.mana, p.manamax, p.maglevel, p.skill_attack, p.skill_defense,
         p.balance, p.sex, p.town_id, p.server_id, p.current_location_id, p.is_online, p.outfit_name,
         a.account_type
    from home_player p
    left join home_account a on a.id = p.account_id
    left join home_vocation v on v.id = p.vocation_id`;

interface PlayerRow {
  id: number;
  account_id: number;
  name: string;
  level: number;
  experience: number;
  vocation_id: number | null;
  vocation_name: string | null;
  health: number;
  healthmax: number;
  mana: number;
  manamax: number;
  maglevel: number;
  skill_attack: number;
  skill_defense: number;
  balance: number;
  sex: number;
  town_id: number | null;
  server_id: number | null;
  current_location_id: number | null;
  is_online: boolean;
  outfit_name: string;
  account_type: number | null;
}

function toPlayer(r: PlayerRow): Player {
  return {
    id: r.id,
    accountId: r.account_id,
    name: r.name,
    level: r.level,
    experience: r.experience,
    vocationId: r.vocation_id,
    vocationName: r.vocation_name,
    health: r.health,
    healthMax: r.healthmax,
    mana: r.mana,
    manaMax: r.manamax,
    magicLevel: r.maglevel,
    skillAttack: r.skill_attack,
    skillDefense: r.skill_defense,
    balance: r.balance,
    sex: r.sex,
    townId: r.town_id,
    serverId: r.server_id,
    currentLocationId: r.current_location_id,
    isOnline: r.is_online,
    outfitName: r.outfit_name,
    isGm: r.account_type === GM_ACCOUNT_TYPE,
  };
}

/** Maps the API's field names to the table's column names. */
const PROGRESS_COLUMNS: Record<keyof PlayerProgress, string> = {
  level: "level",
  experience: "experience",
  health: "health",
  healthMax: "healthmax",
  mana: "mana",
  manaMax: "manamax",
  magicLevel: "maglevel",
  skillAttack: "skill_attack",
  skillDefense: "skill_defense",
  balance: "balance",
  currentLocationId: "current_location_id",
};

export class PgPlayerRepository implements PlayerRepository {
  constructor(private readonly db: Db) {}

  async listByAccount(accountId: number): Promise<Player[]> {
    const { rows } = await this.db.query<PlayerRow>(`${SELECT_PLAYER} where p.account_id = $1 order by p.id`, [accountId]);
    return rows.map(toPlayer);
  }

  async findById(id: number): Promise<Player | null> {
    const { rows } = await this.db.query<PlayerRow>(`${SELECT_PLAYER} where p.id = $1`, [id]);
    return rows[0] ? toPlayer(rows[0]) : null;
  }

  async lock(playerId: number): Promise<void> {
    await this.db.lockPlayer(playerId);
  }

  async findLocked(id: number): Promise<Player | null> {
    const { rows } = await this.db.query<PlayerRow>(`${SELECT_PLAYER} where p.id = $1 for no key update of p`, [id]);
    this.db.holdsPlayer(id);
    return rows[0] ? toPlayer(rows[0]) : null;
  }

  async lockAccount(accountId: number): Promise<void> {
    await this.db.query("select 1 from home_account where id = $1 for no key update", [accountId]);
  }

  async nameExists(name: string): Promise<boolean> {
    const { rowCount } = await this.db.query(`select 1 from home_player where lower(name) = lower($1) limit 1`, [name]);
    return (rowCount ?? 0) > 0;
  }

  async vocationExists(vocationId: number): Promise<boolean> {
    const { rowCount } = await this.db.query(`select 1 from home_vocation where id = $1`, [vocationId]);
    return (rowCount ?? 0) > 0;
  }

  async create(player: NewPlayer): Promise<number> {
    const values: Record<string, unknown> = {
      ...NEW_PLAYER_DEFAULTS,
      name: player.name,
      sex: player.sex,
      account_id: player.accountId,
      vocation_id: player.vocationId,
      town_id: player.townId,
      server_id: player.serverId,
      stamina_updated_at: new Date(),
    };
    const columns = Object.keys(values);
    const placeholders = columns.map((_, i) => `$${i + 1}`).join(", ");
    const { rows } = await this.db.query<{ id: number }>(
      `insert into home_player (${columns.join(", ")}) values (${placeholders}) returning id`,
      Object.values(values),
    );
    return rows[0]!.id;
  }

  async createStarterRows(playerId: number): Promise<void> {
    await this.db.query(`insert into home_inventory (slots, player_id) values ($1, $2)`, [STARTER_BAG_SLOTS, playerId]);
    await this.db.query(`insert into home_equipment (player_id) values ($1)`, [playerId]);
    // The starter kit is a new character's first bag and gear, kept on the server from the start.
    await writePlayerItems(this.db, playerId, starterKit());
    // And the first gold, written in the ledger like any other gold.
    await this.db.query(
      `with g as (update home_player set balance = balance + $2 where id = $1 returning balance)
       insert into home_gold_ledger (player_id, amount, reason, ref, balance_after)
       select $1, $2, 'starter', 'new-character', g.balance from g`, [playerId, GOLD_RULES.starter]);
  }

  async updateProgress(id: number, progress: PlayerProgress): Promise<void> {
    const entries = (Object.keys(PROGRESS_COLUMNS) as (keyof PlayerProgress)[])
      .filter((key) => progress[key] !== undefined)
      .map((key) => [PROGRESS_COLUMNS[key], progress[key]] as const);
    if (entries.length === 0) return;
    const sets = entries.map(([column], i) => `${column} = $${i + 2}`).join(", ");
    await this.db.query(`update home_player set ${sets} where id = $1`, [id, ...entries.map(([, v]) => v)]);
  }
}
