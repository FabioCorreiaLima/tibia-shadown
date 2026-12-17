"""Builds, from the game's own files, the data for phase 3 (vocations, spells
and talents in the database). Run from the repository root:

    python3 tools/content/build_vocations_spells_migration.py

It writes three files:

- tibia-back-end/migrations/009_vocations_spells_talents.sql
- tibia-back-end/migrations/undo/009_undo.sql
- tests/fixtures/phase3_content.json: what GET /content must send for these
  sections. Tests compare the database and the old files against it.

Reads entities/player/vocations/*.tres, the spells they list, and
data/talents/talent_tree.json. The SQL only adds nullable columns and rows to
home_vocation and home_spells, and creates home_talent_node (the site has no
talent table). Nothing that exists is changed or removed.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOCATIONS = ["knight", "paladin", "sorcerer", "druid"]
SQL_OUT = ROOT / "tibia-back-end/migrations/009_vocations_spells_talents.sql"
UNDO_OUT = ROOT / "tibia-back-end/migrations/undo/009_undo.sql"
FIXTURE_OUT = ROOT / "tests/fixtures/phase3_content.json"

# Same texts migration 003 uses, so a vocation the site already has keeps its own.
DESCRIPTIONS = {
    "knight": "Mestre do combate corpo a corpo e das armas brancas.",
    "paladin": "Arqueiro sagrado que luta de longe.",
    "sorcerer": "Mestre da magia de ataque.",
    "druid": "Curandeiro que usa a força da natureza.",
}
# SpellData.CastType and SpellData.Element, in the order of the enums.
CAST_TYPES = ["target", "area", "wave", "projectile", "buff", "stance"]
ELEMENTS = ["physical", "fire", "energy", "ice", "earth", "holy", "death"]
# The defaults written in abilities/base/spell_data.gd.
SPELL_DEFAULTS = {
    "mana_cost": 0.0, "cooldown": 1.0, "damage": 0.0, "heal_amount": 0.0, "level_required": 1,
    "cast_type": 3, "element": 0, "duration": 0.5, "area_radius": 48.0, "projectile_speed": 300.0,
    "damage_buff_multiplier": 1.0, "defense_buff": 0.0, "speed_buff_multiplier": 1.0,
    "taunt_targets": False, "support_target_group": "player", "unlocked_by_default": True, "orbit": False,
}


def parse_value(raw):
    raw = raw.strip()
    if raw in ("true", "false"):
        return raw == "true"
    if raw.startswith('"') or raw.startswith('&"'):
        return raw.lstrip("&").strip('"')
    if raw.startswith("ExtResource("):
        return ("ref", re.search(r'"([^"]+)"', raw).group(1))
    if re.fullmatch(r"-?\d+", raw):
        return int(raw)
    if re.fullmatch(r"-?\d+\.\d*", raw):
        return float(raw)
    return raw


def read_tres(path):
    """The ext_resource paths by id and the properties of the [resource] block."""
    text = path.read_text(encoding="utf-8")
    refs = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*?path="([^"]+)"[^\]]*?id="([^"]+)"\]', text)}
    props = {}
    for line in text.split("[resource]", 1)[1].strip().splitlines():
        key, _, raw = line.partition(" = ")
        props[key.strip()] = raw
    return refs, props


def spell_record(path):
    refs, props = read_tres(path)
    values = {}
    for key, default in SPELL_DEFAULTS.items():
        values[key] = parse_value(props[key]) if key in props else default
    icon_ref = parse_value(props["icon"])[1]
    return {
        "spell_name": parse_value(props["spell_name"]),
        "display_name": parse_value(props["display_name"]),
        "mana_cost": float(values["mana_cost"]),
        "cooldown": float(values["cooldown"]),
        "damage": float(values["damage"]),
        "heal_amount": float(values["heal_amount"]),
        "level_required": int(values["level_required"]),
        "cast_type": CAST_TYPES[int(values["cast_type"])],
        "element": ELEMENTS[int(values["element"])],
        "duration": float(values["duration"]),
        "area_radius": float(values["area_radius"]),
        "projectile_speed": float(values["projectile_speed"]),
        "damage_buff_multiplier": float(values["damage_buff_multiplier"]),
        "defense_buff": float(values["defense_buff"]),
        "speed_buff_multiplier": float(values["speed_buff_multiplier"]),
        "taunt_targets": bool(values["taunt_targets"]),
        "support_target_group": str(values["support_target_group"]),
        "unlocked_by_default": bool(values["unlocked_by_default"]),
        "orbit": bool(values["orbit"]),
        "icon": Path(refs[icon_ref]).stem,
    }


def read_vocation(vocation_id):
    path = ROOT / f"entities/player/vocations/{vocation_id}.tres"
    refs, props = read_tres(path)
    spell_ids = re.findall(r'ExtResource\("([^"]+)"\)', props["spells"].split("(", 1)[1])
    spells = [Path(refs[i]).stem for i in spell_ids]
    return {
        "name": parse_value(props["display_name"]),
        "description": DESCRIPTIONS[vocation_id],
        "max_health": float(parse_value(props["max_health"])),
        "max_mana": float(parse_value(props["max_mana"])),
        "mana_regeneration": float(parse_value(props["mana_regeneration"])),
        "movement_speed": float(parse_value(props["movement_speed"])),
        "defense": float(parse_value(props["defense"])),
        "spells": spells,
    }


def q(value):
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    return "'" + str(value).replace("'", "''") + "'"


def build():
    vocations, spells, order = {}, {}, 0
    for vocation_id in VOCATIONS:
        record = read_vocation(vocation_id)
        vocations[vocation_id] = record
        for stem in record["spells"]:
            spell = spell_record(ROOT / f"abilities/spells/{vocation_id}/{stem}.tres")
            spell["vocation"] = vocation_id
            spell["order"] = order
            spells[stem] = spell
            order += 1
    tree = json.loads((ROOT / "data/talents/talent_tree.json").read_text(encoding="utf-8"))
    talents = {"points_per_levels": tree["points_per_levels"], "nodes": tree["nodes"]}
    return vocations, spells, talents


def vocation_sql(vocations):
    rows = ",\n  ".join(
        "(" + ", ".join([q(key), q(v["name"]), q(v["description"]), q(v["max_health"]), q(v["max_mana"]),
                         q(v["mana_regeneration"]), q(v["movement_speed"]), q(v["defense"])]) + ")"
        for key, v in vocations.items()
    )
    return f"""-- 2. The 4 vocations: added if the site lacks them (as migration 003 does), then
-- given the game's key and stats.
insert into home_vocation (name, description)
select v.name, v.description from (values
  {", ".join("(" + q(v["name"]) + ", " + q(v["description"]) + ")" for v in vocations.values())}
) as v(name, description)
where not exists (select 1 from home_vocation h where lower(h.name) = lower(v.name));

update home_vocation h
   set game_key = v.game_key, max_health = v.max_health, max_mana = v.max_mana,
       mana_regeneration = v.mana_regeneration, movement_speed = v.movement_speed, defense = v.defense
  from (values
  {rows}
) as v(game_key, name, description, max_health, max_mana, mana_regeneration, movement_speed, defense)
 where lower(h.name) = lower(v.name) and h.game_key is null;
"""


def spell_sql(vocations, spells):
    rows = []
    for key, s in spells.items():
        vocation_name = vocations[s["vocation"]]["name"]
        rows.append("(" + ", ".join([
            q(key), q(s["order"]), q(s["display_name"]), q(s["spell_name"]), q(vocation_name),
            q(s["level_required"]), q(int(round(s["mana_cost"]))), q(int(round(s["heal_amount"]))),
            q(s["cooldown"]), q(s["damage"]), q(s["heal_amount"]), q(s["cast_type"]), q(s["element"]),
            q(s["duration"]), q(s["area_radius"]), q(s["projectile_speed"]), q(s["damage_buff_multiplier"]),
            q(s["defense_buff"]), q(s["speed_buff_multiplier"]), q(s["taunt_targets"]),
            q(s["support_target_group"]), q(s["unlocked_by_default"]), q(s["orbit"]), q(s["icon"]),
        ]) + ")")
    body = ",\n  ".join(rows)
    return f"""-- 3. The {len(spells)} spells of the four vocations, in the order each vocation lists them.
-- name is the display name and spell_words the words said ("exori ico").
insert into home_spells (
  game_key, game_order, name, spell_words, vocation, level, mana, heal_min,
  cooldown, damage, heal_amount, cast_type, element, duration, area_radius, projectile_speed,
  damage_buff_multiplier, defense_buff, speed_buff_multiplier, taunt_targets,
  support_target_group, unlocked_by_default, orbit, icon_key, price, prem, heal_max, status
)
select v.game_key, v.game_order, v.name, v.spell_words, v.vocation, v.level, v.mana, v.heal_min,
       v.cooldown, v.damage, v.heal_amount, v.cast_type, v.element, v.duration, v.area_radius, v.projectile_speed,
       v.damage_buff_multiplier, v.defense_buff, v.speed_buff_multiplier, v.taunt_targets,
       v.support_target_group, v.unlocked_by_default, v.orbit, v.icon_key, 0, false, v.heal_min, true
from (values
  {body}
) as v(game_key, game_order, name, spell_words, vocation, level, mana, heal_min,
       cooldown, damage, heal_amount, cast_type, element, duration, area_radius, projectile_speed,
       damage_buff_multiplier, defense_buff, speed_buff_multiplier, taunt_targets,
       support_target_group, unlocked_by_default, orbit, icon_key)
on conflict (game_key) where game_key is not null do nothing;
"""


def talent_sql(talents):
    rows = []
    for position, n in enumerate(talents["nodes"]):
        rows.append("(" + ", ".join([
            q(n["id"]), q(position), q(n["title"]), q(n["desc"]), q(n["col"]), q(n["row"]),
            q(n["parent"] or None), q(n["level"]), q(n["cost"]), q(n["branch"]),
            q(json.dumps(n["bonus"], ensure_ascii=False)) + "::jsonb",
        ]) + ")")
    body = ",\n  ".join(rows)
    return f"""-- 4. The talent tree: {len(talents["nodes"])} nodes. The site has no talent table, so this one is new.
-- parent is null for the first node; bonus holds what the node gives.
insert into home_talent_node (game_key, game_order, title, description, col, row, parent_key, level, cost, branch, bonus)
values
  {body}
on conflict (game_key) do nothing;
"""


def sql(vocations, spells, talents):
    return f"""-- Vocations, spells and talents of the game in the home_* tables (phase 3 of the plan).
-- Generated by tools/content/build_vocations_spells_migration.py from the game's
-- vocation and spell files and data/talents/talent_tree.json.
-- Only adds nullable columns and new rows to home_vocation and home_spells, and
-- creates home_talent_node; no existing column or row changes.
-- Undo: migrations/undo/009_undo.sql.

-- 1. New columns. game_key is the game's name for the row; null means "not a game row".
alter table home_vocation add column if not exists game_key varchar(32);
alter table home_vocation add column if not exists max_health double precision;
alter table home_vocation add column if not exists max_mana double precision;
alter table home_vocation add column if not exists mana_regeneration double precision;
alter table home_vocation add column if not exists movement_speed double precision;
alter table home_vocation add column if not exists defense double precision;
create unique index if not exists home_vocation_game_key_idx on home_vocation (game_key) where game_key is not null;

alter table home_spells add column if not exists game_key varchar(64);
alter table home_spells add column if not exists game_order integer;
alter table home_spells add column if not exists cooldown double precision;
alter table home_spells add column if not exists damage double precision;
alter table home_spells add column if not exists heal_amount double precision;
alter table home_spells add column if not exists cast_type varchar(16);
alter table home_spells add column if not exists element varchar(16);
alter table home_spells add column if not exists duration double precision;
alter table home_spells add column if not exists area_radius double precision;
alter table home_spells add column if not exists projectile_speed double precision;
alter table home_spells add column if not exists damage_buff_multiplier double precision;
alter table home_spells add column if not exists defense_buff double precision;
alter table home_spells add column if not exists speed_buff_multiplier double precision;
alter table home_spells add column if not exists taunt_targets boolean;
alter table home_spells add column if not exists support_target_group varchar(32);
alter table home_spells add column if not exists unlocked_by_default boolean;
alter table home_spells add column if not exists orbit boolean;
alter table home_spells add column if not exists icon_key varchar(64);
create unique index if not exists home_spells_game_key_idx on home_spells (game_key) where game_key is not null;

create table if not exists home_talent_node (
  game_key     varchar(64) primary key,
  game_order   integer      not null,
  title        varchar(80)  not null,
  description  varchar(200) not null,
  col          smallint     not null,
  row          smallint     not null,
  parent_key   varchar(64)  references home_talent_node (game_key),
  level        smallint     not null,
  cost         smallint     not null,
  branch       varchar(16)  not null,
  bonus        jsonb        not null default '{{}}'::jsonb
);

{vocation_sql(vocations)}
{spell_sql(vocations, spells)}
{talent_sql(talents)}
-- 5. Raise the content version so the game downloads the new sections.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
"""


def undo_sql():
    return """-- Undoes 009_vocations_spells_talents.sql. Run by hand only, never by migrate.
-- The four vocation rows are kept (migration 003 may have created them); only
-- what 009 added to them is removed.
begin;
drop table if exists home_talent_node;
delete from home_spells where game_key is not null;
drop index if exists home_spells_game_key_idx;
alter table home_spells drop column if exists game_key, drop column if exists game_order,
  drop column if exists cooldown, drop column if exists damage, drop column if exists heal_amount,
  drop column if exists cast_type, drop column if exists element, drop column if exists duration,
  drop column if exists area_radius, drop column if exists projectile_speed,
  drop column if exists damage_buff_multiplier, drop column if exists defense_buff,
  drop column if exists speed_buff_multiplier, drop column if exists taunt_targets,
  drop column if exists support_target_group, drop column if exists unlocked_by_default,
  drop column if exists orbit, drop column if exists icon_key;
drop index if exists home_vocation_game_key_idx;
alter table home_vocation drop column if exists game_key, drop column if exists max_health,
  drop column if exists max_mana, drop column if exists mana_regeneration,
  drop column if exists movement_speed, drop column if exists defense;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '009_vocations_spells_talents.sql';
commit;
"""


def main():
    vocations, spells, talents = build()
    SQL_OUT.write_text(sql(vocations, spells, talents), encoding="utf-8")
    UNDO_OUT.write_text(undo_sql(), encoding="utf-8")
    FIXTURE_OUT.parent.mkdir(parents=True, exist_ok=True)
    # What /content sends: spells keyed by game key, without the generator's helper fields.
    content_spells = {k: {f: v for f, v in s.items() if f != "order"} for k, s in spells.items()}
    content = {"vocations": vocations, "spells": content_spells, "talents": talents}
    FIXTURE_OUT.write_text(json.dumps(content, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(vocations)} vocations, {len(spells)} spells, {len(talents['nodes'])} talent nodes")


if __name__ == "__main__":
    main()
