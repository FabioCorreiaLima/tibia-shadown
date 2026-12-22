import type { Queryable } from "../../database/pool.js";
import type { PlayerSpell, Spell, SpellRepository } from "./spell.repository.js";
import { containing } from "../../shared/text.js";

const COLUMNS = `s.id, s.name, s.spell_words, s.image, s."group", s.vocation, s.level, s.mana, s.price, s.prem, s.heal_min, s.heal_max`;

interface SpellRow {
  id: number; name: string; spell_words: string | null; image: string | null; group: string | null;
  vocation: string | null; level: number; mana: number; price: number; prem: boolean; heal_min: number; heal_max: number;
  learned?: boolean;
}

const toSpell = (r: SpellRow): Spell => ({
  id: r.id, name: r.name, words: r.spell_words, image: r.image, group: r.group, vocation: r.vocation,
  level: r.level, mana: r.mana, price: r.price, premium: r.prem, healMin: r.heal_min, healMax: r.heal_max,
});

export class PgSpellRepository implements SpellRepository {
  constructor(private readonly db: Queryable) {}

  async list(vocation?: string): Promise<Spell[]> {
    const { rows } = vocation
      ? await this.db.query<SpellRow>(`select ${COLUMNS} from home_spells s where s.status = true and s.vocation ilike $1 order by s.level, s.name`, [containing(vocation)])
      : await this.db.query<SpellRow>(`select ${COLUMNS} from home_spells s where s.status = true order by s.level, s.name`);
    return rows.map(toSpell);
  }

  async listForPlayer(playerId: number): Promise<PlayerSpell[]> {
    const { rows } = await this.db.query<SpellRow>(
      `select ${COLUMNS}, sp.status as learned
         from home_spellsplayer sp join home_spells s on s.id = sp.spell_id
        where sp.player_id = $1 order by s.level, s.name`,
      [playerId],
    );
    return rows.map((r) => ({ ...toSpell(r), learned: r.learned ?? false }));
  }
}
