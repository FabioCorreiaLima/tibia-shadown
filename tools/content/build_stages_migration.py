"""Builds tibia-back-end/migrations/027_stages_in_home_tables.sql from the game's
own files: the monster roster, the boss resources and the stage profiles.
Run from the repository root:

    python3 tools/content/build_stages_migration.py

The stages themselves are copied from game_stage, so the titles, levels and
order in the database are the ones that stay. Its undo is written by hand.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tibia-back-end/migrations/027_stages_in_home_tables.sql"
ROSTER = json.loads((ROOT / "entities/enemies/data/enemy_roster.json").read_text(encoding="utf-8"))


def text(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def field(source: str, name: str) -> str:
    found = re.search(rf'^{name} = (?:"((?:[^"\\]|\\.)*)"|([\d.]+))$', source, re.M)
    if not found:
        raise SystemExit(f"{name} not found")
    return found.group(1).replace('\\"', '"') if found.group(1) is not None else found.group(2)


def main() -> None:
    monsters = [
        f"  ({text(m['id'])}, {text(m['name'])}, {int(m['max_hp'])}, {int(m['projectile_damage'])}, null, "
        f"{int(m['xp_reward'])}, {text(m['family'])}, null)"
        for m in ROSTER
    ]
    bosses = {}
    for path in sorted((ROOT / "entities/bosses/data").glob("*.tres")):
        source = path.read_text(encoding="utf-8")
        key = field(source, "enemy_id")
        monsters.append(
            f"  ({text(key)}, {text(field(source, 'display_name'))}, {int(float(field(source, 'max_health')))}, null, "
            f"{int(float(field(source, 'defense')))}, {int(float(field(source, 'experience_reward')))}, 'boss', "
            f"{text(field(source, 'lore'))})")
        bosses[path.name] = key

    known = {m["id"] for m in ROSTER}
    links = []
    for scene in sorted((ROOT / "world/stages").glob("*.tscn")):
        source = scene.read_text(encoding="utf-8")
        boss = re.search(r"res://entities/bosses/data/(\w+\.tres)", source)
        if not boss:
            continue
        profile = re.search(r"res://world/stages/profiles/(\w+\.tres)", source)
        if profile:
            resource = (ROOT / "world/stages/profiles" / profile.group(1)).read_text(encoding="utf-8")
            keys = re.findall(r'"(\w+)"', re.search(r"enemy_profile_ids = .*", resource).group(0))
        else:  # no profile: the waves draw from every common monster
            keys = [m["id"] for m in ROSTER if not m["boss"]]
        missing = set(keys) - known
        if missing:
            raise SystemExit(f"{scene.name}: unknown monsters {missing}")
        for key in [*keys, bosses[boss.group(1)]]:
            links.append(f"  ({text(scene.stem)}, {text(key)})")

    OUT.write_text(TEMPLATE.replace("@MONSTERS@", ",\n".join(monsters)).replace("@LINKS@", ",\n".join(links)), encoding="utf-8")
    print(f"{len(monsters)} monsters, {len(links)} stage monsters -> {OUT.relative_to(ROOT)}")


TEMPLATE = """\
-- 027: the stages move to the home_* tables made for this (written by
-- tools/content/build_stages_migration.py).
-- * home_location: each stage is a place of the new home_city 'Shadown'.
-- * home_monster and home_locationmonster: the game's monsters and bosses
--   (race = 'boss') and the stages they live in.
-- * home_pvecombatlog: every finished run. Records, and the danger level each
--   character reached, are read from it, so they need no table of their own.
-- * home_activepvecombat: the run under way, tied to the boss of its stage.
-- Runs and records are copied and compared; if one does not match, everything
-- is rolled back. game_stage, game_stage_run, game_stage_progress,
-- game_stage_open_run and home_stage_danger stay as they are, unused, until a
-- later migration. A run under way at that moment has to be started again.
set local lock_timeout = '10s';

-- 1. New columns; null on rows that are not from the game.
alter table home_location add column if not exists game_key varchar(64);
alter table home_location add column if not exists status boolean not null default true;
create unique index if not exists home_location_game_key_idx on home_location (game_key) where game_key is not null;
alter table home_monster add column if not exists game_key varchar(64);
create unique index if not exists home_monster_game_key_idx on home_monster (game_key) where game_key is not null;
alter table home_pvecombatlog add column if not exists location_id bigint references home_location(id);
alter table home_pvecombatlog add column if not exists danger smallint;
alter table home_pvecombatlog add column if not exists score bigint;
alter table home_pvecombatlog add column if not exists experience_gained bigint;
alter table home_pvecombatlog add column if not exists gold_gained bigint;
create index if not exists home_pvecombatlog_player_location_idx on home_pvecombatlog (player_id, location_id) where location_id is not null;
create index if not exists home_pvecombatlog_location_idx on home_pvecombatlog (location_id) where location_id is not null;
alter table home_activepvecombat add column if not exists run_id uuid;
alter table home_activepvecombat add column if not exists danger smallint;
create unique index if not exists home_activepvecombat_run_idx on home_activepvecombat (run_id) where run_id is not null;

-- 2. The stages, as places of one city.
insert into home_city (name, description, posx, posy, posx_map, posy_map)
select 'Shadown', 'A cidade do portal, de onde partem as caçadas.', 0, 0, 0, 0
 where not exists (select 1 from home_city where name = 'Shadown');

insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
select s.id, s.title, s.description, s.level_required, s.sort_order,
       (select min(id) from home_city where name = 'Shadown'), null, false, false, s.available
  from game_stage s
on conflict (game_key) where game_key is not null do nothing;

-- 3. The monsters and where they live.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, v.defense, v.experience, v.race, v.description, true
  from (values
@MONSTERS@
  ) as v(game_key, name, health, attack, defense, experience, race, description)
on conflict (game_key) where game_key is not null do nothing;

insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
@LINKS@
  ) as v(stage, monster)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. The finished runs. Columns of the site's own combat stay 0 or empty.
lock table game_stage_run, game_stage_progress, home_stage_danger in share mode;

insert into home_pvecombatlog (
  date, player_id, location_id, monster, status_combat, time_combat, score, monsters_killed,
  experience_gained, gold_gained, danger, level, vocation, initial_player_health, player_health_lost,
  average_damage_player_caused, average_damage_monster_caused, loot_received, loot_not_received,
  health_recovered, mana_spent_on_healing, total_turns, initial_player_healthmax,
  total_damage_to_monsters, total_damage_to_player, healing_spells_used)
select r.finished_at, r.player_id, l.id, l.name, case when r.cleared then 'victory' else 'defeat' end,
       r.time_seconds, r.score, r.kills, r.experience_gained, r.gold_gained, null, p.level, v.name,
       0, 0, 0, 0, '[]', '[]', 0, 0, 0, 0, 0, 0, '[]'
  from game_stage_run r
  join home_location l on l.game_key = r.stage_id
  join home_player p on p.id = r.player_id
  left join home_vocation v on v.id = p.vocation_id
 order by r.id;

-- The highest danger level cleared goes on that character's last win there.
update home_pvecombatlog g set danger = d.best_cleared
  from home_stage_danger d join home_location l on l.game_key = d.stage_id
 where g.id = (select max(x.id) from home_pvecombatlog x
                where x.player_id = d.player_id and x.location_id = l.id and x.status_combat = 'victory');

-- 5. Compare.
do $$
begin
  if exists (select 1 from home_location l where l.game_key is not null and not exists (
       select 1 from home_locationmonster lm join home_monster m on m.id = lm.monster_id
        where lm.location_id = l.id and m.race = 'boss')) then
    raise exception '027: a stage has no boss';
  end if;
  if (select count(*) from home_pvecombatlog where location_id is not null) <> (select count(*) from game_stage_run) then
    raise exception '027: the number of runs did not match after the copy';
  end if;
  if exists (
    select player_id, stage_id, runs::bigint, clears::bigint, best_time_seconds, best_score, total_kills from game_stage_progress
    except
    select g.player_id, l.game_key, count(*), count(*) filter (where g.status_combat = 'victory'),
           min(g.time_combat) filter (where g.status_combat = 'victory'), max(g.score), sum(g.monsters_killed)::bigint
      from home_pvecombatlog g join home_location l on l.id = g.location_id group by g.player_id, l.game_key) then
    raise exception '027: a record did not match after the copy';
  end if;
  if exists (
    select player_id, stage_id, best_cleared from home_stage_danger
    except
    select g.player_id, l.game_key, max(g.danger)
      from home_pvecombatlog g join home_location l on l.id = g.location_id
     where g.status_combat = 'victory' group by g.player_id, l.game_key) then
    raise exception '027: a danger level did not match after the copy';
  end if;
end $$;
"""

if __name__ == "__main__":
    main()
