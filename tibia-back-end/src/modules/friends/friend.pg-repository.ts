import type { Db } from "../../database/pool.js";
import type { Friend, FriendMessage, FriendRepository } from "./friend.repository.js";

/** The relation between $1 and $2, whoever asked. */
const BETWEEN = "((from_player_id = $1 and to_player_id = $2) or (from_player_id = $2 and to_player_id = $1))";

export class PgFriendRepository implements FriendRepository {
  constructor(private readonly db: Db) {}

  async findByName(name: string) {
    const { rows } = await this.db.query<{ id: number }>("select id from home_player where lower(name) = lower($1)", [name]);
    return rows[0]?.id ?? null;
  }

  async list(playerId: number) {
    const { rows } = await this.db.query<Friend>(
      `with known as (
         select from_player_id as id, status, false as mine from home_friendrelation where to_player_id = $1
         union all
         select to_player_id, status, true from home_friendrelation where from_player_id = $1)
       select p.id as "playerId", p.name, p.level, v.name as vocation,
              case when k.status = 'accepted' then 'friend' when k.mine then 'sent' else 'received' end as status,
              (select count(*)::int from home_chatlog c where c.receiver_id = $1 and c.sender_id = p.id and c.unread) as unread
         from known k join home_player p on p.id = k.id left join home_vocation v on v.id = p.vocation_id
        where k.status in ('accepted', 'pending')
        order by k.status, lower(p.name)`, [playerId]);
    return rows;
  }

  async ask(from: number, to: number, at: Date) {
    await this.db.query(
      `insert into home_friendrelation (from_player_id, to_player_id, status, created_at) values ($1, $2, 'pending', $3)
       on conflict (from_player_id, to_player_id) do nothing`, [from, to, at]);
  }

  async accept(from: number, to: number) {
    const { rowCount } = await this.db.query(
      "update home_friendrelation set status = 'accepted' where from_player_id = $1 and to_player_id = $2 and status = 'pending'", [from, to]);
    return (rowCount ?? 0) > 0;
  }

  async remove(a: number, b: number) {
    const { rowCount } = await this.db.query(`delete from home_friendrelation where ${BETWEEN}`, [a, b]);
    return (rowCount ?? 0) > 0;
  }

  async areFriends(a: number, b: number) {
    const { rowCount } = await this.db.query(`select 1 from home_friendrelation where ${BETWEEN} and status = 'accepted' limit 1`, [a, b]);
    return (rowCount ?? 0) > 0;
  }

  async messages(a: number, b: number, most: number) {
    const { rows } = await this.db.query<FriendMessage>(
      `select id, sender_id as "from", message as text, "timestamp" as at from home_chatlog
        where ((sender_id = $1 and receiver_id = $2) or (sender_id = $2 and receiver_id = $1)) and not is_system
        order by id desc limit $3`, [a, b, most]);
    return rows.reverse();
  }

  async send(from: number, to: number, text: string, at: Date) {
    await this.db.query(
      `insert into home_chatlog (sender_id, receiver_id, message, "timestamp", is_system, unread) values ($1, $2, $3, $4, false, true)`,
      [from, to, text, at]);
  }

  async markRead(reader: number, from: number) {
    await this.db.query("update home_chatlog set unread = false where receiver_id = $1 and sender_id = $2 and unread", [reader, from]);
  }

  async countSentSince(playerId: number, since: Date) {
    const { rows } = await this.db.query<{ n: number }>(
      `select count(*)::int as n from home_chatlog where sender_id = $1 and "timestamp" > $2 and not is_system`, [playerId, since]);
    return rows[0]?.n ?? 0;
  }
}
