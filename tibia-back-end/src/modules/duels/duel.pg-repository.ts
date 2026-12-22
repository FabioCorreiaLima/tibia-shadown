import type { Queryable } from "../../database/pool.js";
import { DUEL_POINTS, type DuelHistoryEntry, type DuelRecord, type DuelRepository, type DuelStanding } from "./duel.repository.js";

interface StandingRow {
  position: number; id: number; name: string; level: number; vocation: string | null; wins: number; losses: number; draws: number;
}

/** The season table: $1 and $2 are its first moment and the next season's, $3 and $4 the points of a win and a draw. */
const RANKED = `with sides as (
    select attacker_id as player_id,
           (winner = 1)::int as win, (winner = 2)::int as loss, (winner is null)::int as draw
      from home_pvpcombatlog where timestamp >= $1 and timestamp < $2
    union all
    select defender_id,
           (winner = 2)::int, (winner = 1)::int, (winner is null)::int
      from home_pvpcombatlog where timestamp >= $1 and timestamp < $2
  ), totals as (
    select player_id, coalesce(sum(win), 0)::int as wins, coalesce(sum(loss), 0)::int as losses, sum(draw)::int as draws
      from sides group by player_id
  ), ranked as (
    select row_number() over (order by (t.wins * $3::int + t.draws * $4::int) desc, t.wins desc, t.losses asc, p.id asc)::int as position,
           p.id, p.name, p.level, v.name as vocation, t.wins, t.losses, t.draws
      from totals t
      join home_player p on p.id = t.player_id
      left join home_vocation v on v.id = p.vocation_id
  )`;

const toStanding = (r: StandingRow): DuelStanding => ({
  playerId: r.id, name: r.name, level: r.level, vocation: r.vocation,
  wins: r.wins, losses: r.losses, draws: r.draws,
  points: r.wins * DUEL_POINTS.win + r.draws * DUEL_POINTS.draw,
});

/**
 * Ranked duels in home_pvpcombatlog. `winner` is 1 for the challenger
 * (attacker_id), 2 for the challenged character (defender_id), null for a draw.
 * Duels take no experience, ammunition or potions, so those columns are 0 or null.
 */
export class PgDuelRepository implements DuelRepository {
  constructor(private readonly db: Queryable) {}

  async insert(d: DuelRecord) {
    const a = d.attacker;
    const b = d.defender;
    const { rows } = await this.db.query<{ id: string }>(
      `insert into home_pvpcombatlog (
         winner, timestamp, attacker_id, defender_id, total_turns,
         initial_attacker_level, final_attacker_level, initial_defender_level, final_defender_level,
         initial_attacker_health, final_attacker_health, attacker_health_lost,
         initial_defender_health, final_defender_health, defender_health_lost,
         initial_attacker_attack, final_attacker_attack, initial_attacker_defense, final_attacker_defense,
         initial_defender_attack, final_defender_attack, initial_defender_defense, final_defender_defense,
         attacker_total_damage, attacker_average_damage, attacker_critical_hits,
         defender_total_damage, defender_average_damage, defender_critical_hits,
         attacker_ammo_spent, defender_ammo_spent, attacker_exp_lost, defender_exp_lost,
         attacker_health_recovered, attacker_mana_spent, defender_health_recovered, defender_mana_spent,
         combat_detail_json)
       values ($1, $2, $3, $4, $5,
         $6, $6, $7, $7,
         $8::int, $8::int - $9::int, $9::int,
         $10::int, $10::int - $11::int, $11::int,
         $12, $12, $13, $13,
         $14, $14, $15, $15,
         $16, $17, $18,
         $19, $20, $21,
         0, 0, 0, 0,
         0, 0, 0, 0,
         $22::jsonb)
       returning id`,
      [d.winner, d.at, d.attackerId, d.defenderId, d.turns,
        a.level, b.level,
        a.health, a.healthLost,
        b.health, b.healthLost,
        a.attack, a.defense,
        b.attack, b.defense,
        a.totalDamage, a.averageDamage, a.criticalHits,
        b.totalDamage, b.averageDamage, b.criticalHits,
        JSON.stringify(d.detail)],
    );
    return Number(rows[0]!.id);
  }

  async countSince(playerId: number, since: Date) {
    const { rows } = await this.db.query<{ n: number }>(
      `select count(*)::int as n from home_pvpcombatlog
        where timestamp >= $2 and (attacker_id = $1 or defender_id = $1)`,
      [playerId, since],
    );
    return rows[0]!.n;
  }

  async countPairSince(a: number, b: number, since: Date) {
    const { rows } = await this.db.query<{ n: number }>(
      `select count(*)::int as n from home_pvpcombatlog
        where timestamp >= $3
          and ((attacker_id = $1 and defender_id = $2) or (attacker_id = $2 and defender_id = $1))`,
      [a, b, since],
    );
    return rows[0]!.n;
  }

  async standings(from: Date, to: Date, limit: number): Promise<DuelStanding[]> {
    const { rows } = await this.db.query<StandingRow>(
      `${RANKED} select * from ranked order by position limit $5`, [from, to, DUEL_POINTS.win, DUEL_POINTS.draw, limit]);
    return rows.map(toStanding);
  }

  async standingOf(playerId: number, from: Date, to: Date) {
    const { rows } = await this.db.query<StandingRow>(
      `${RANKED} select * from ranked where id = $5`, [from, to, DUEL_POINTS.win, DUEL_POINTS.draw, playerId]);
    return rows[0] ? { position: rows[0].position, standing: toStanding(rows[0]) } : null;
  }

  async history(playerId: number, limit: number): Promise<DuelHistoryEntry[]> {
    const { rows } = await this.db.query<{
      id: string; at: Date; attacker_id: string; defender_id: string; winner: number | null; opponent_name: string;
    }>(
      `select l.id, l.timestamp as at, l.attacker_id, l.defender_id, l.winner, o.name as opponent_name
         from home_pvpcombatlog l
         join home_player o on o.id = case when l.attacker_id = $1 then l.defender_id else l.attacker_id end
        where l.attacker_id = $1 or l.defender_id = $1
        order by l.timestamp desc, l.id desc
        limit $2`,
      [playerId, limit],
    );
    return rows.map((r) => {
      const mine = Number(r.attacker_id) === playerId ? 1 : 2;
      return {
        id: Number(r.id), at: new Date(r.at).toISOString(),
        opponentId: mine === 1 ? Number(r.defender_id) : Number(r.attacker_id),
        opponentName: r.opponent_name,
        result: r.winner === null ? "draw" : r.winner === mine ? "win" : "loss",
      };
    });
  }
}
