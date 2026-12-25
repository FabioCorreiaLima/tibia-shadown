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
home_vocation and home_spells, and creates home_talent_tree and
home_talent_node (the site has no talent tables). Nothing that exists is changed or removed.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOCATIONS = ["knight", "paladin", "sorcerer", "druid"]
# The game has one talent tree; its key in home_talent_tree.
TREE_KEY = "main"
SQL_OUT = ROOT / "tibia-back-end/migrations/009_vocations_spells_talents.sql"
# Talent nodes added after 009 was applied; each comes in its own migration
# (010 for these two). 009 must stay as it was applied, so it leaves them out,
# while the fixture, which is what GET /content sends today, keeps them.
NODES_ADDED_LATER = {"hunter_instinct", "regeneration"}
SQL_010_OUT = ROOT / "tibia-back-end/migrations/010_talents_from_upgrades.sql"
UNDO_010_OUT = ROOT / "tibia-back-end/migrations/undo/010_undo.sql"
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
CAST_TYPES = ["target", "area", "wave", "projectile", "buff", "stance", "chain", "grenade", "field", "passive", "summon"]
# home_spells.vocation of the spells every vocation has, whose files are in abilities/spells/shared.
SHARED = "all"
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
    spells = [refs[i].removeprefix("res://") for i in spell_ids]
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


def spell_key(path):
    """The game_key of a spell file; the ones of shared/ may repeat the name of one of a vocation."""
    stem = Path(path).stem
    return f"shared_{stem}" if Path(path).parent.name == "shared" else stem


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
        for path in record["spells"]:
            key = spell_key(path)
            if key not in spells:
                spells[key] = {**spell_record(ROOT / path), "vocation": SHARED if key.startswith("shared_") else vocation_id, "order": order, "file": path}
                order += 1
        record["spells"] = [spell_key(path) for path in record["spells"]]
    tree = json.loads((ROOT / "data/talents/talent_tree.json").read_text(encoding="utf-8"))
    talents = {"columns": tree["columns"], "rows": tree["rows"],
               "points_per_levels": tree["points_per_levels"], "nodes": tree["nodes"]}
    return vocations, spells, talents


def vocation_sql(vocations):
    rows = ",\n  ".join(
        "(" + ", ".join([q(v["name"]), q(v["max_health"]), q(v["max_mana"]), q(v["mana_regeneration"]),
                         q(v["movement_speed"]), q(v["defense"]), q(v["description"])]) + ")"
        for v in vocations.values()
    )
    return f"""-- 2. The 4 vocations: added if the site lacks them (as migration 003 does), then
-- given the game's starting stats and the text of the choosing screen.
insert into home_vocation (name, description)
select v.name, v.title from (values
  {", ".join("(" + q(key) + ", " + q(v["name"]) + ")" for key, v in vocations.items())}
) as v(name, title)
where not exists (select 1 from home_vocation h where lower(h.name) = lower(v.name));

update home_vocation h
   set start_health = v.start_health, start_mana = v.start_mana, mana_regeneration = v.mana_regeneration,
       movement_speed = v.movement_speed, defense = v.defense, selection_text = v.selection_text
  from (values
  {rows}
) as v(name, start_health, start_mana, mana_regeneration, movement_speed, defense, selection_text)
 where lower(h.name) = lower(v.name) and h.start_health is null;
"""


# What goes in home_spells.effect_data: the rest of SpellData, under its own names,
# plus "order" (place in the vocation lists) and "icon" (name of the icon image).
EFFECT_DATA_KEYS = [
    "order", "duration", "area_radius", "projectile_speed", "damage_buff_multiplier",
    "defense_buff", "speed_buff_multiplier", "taunt_targets", "support_target_group",
    "unlocked_by_default", "orbit", "icon",
]
# home_spells columns the site requires (not null, no default); a game spell gives none.
SITE_BONUS_COLUMNS = [
    "bonus_equipment_attack", "bonus_equipment_defense", "bonus_equipment_magic",
    "bonus_equipment_movement_speed_to_travel", "bonus_equipment_slots", "bonus_food_heal_amount",
    "bonus_food_mana_amount", "bonus_potion_attack_amount", "bonus_potion_defense_amount",
    "bonus_potion_effect_duration", "bonus_potion_heal_amount", "bonus_potion_magic_amount",
    "bonus_potion_mana_amount", "bonus_potion_movement_speed_to_travel_amount",
]


def whole(value, what):
    """The site keeps mana and healing as integers; stop if a spell file has a fraction."""
    if float(value) != int(value):
        raise SystemExit(f"{what} = {value} is not a whole number; home_spells keeps it as integer")
    return int(value)


def spell_sql(vocations, spells):
    rows = []
    for key, s in spells.items():
        vocation_name = vocations[s["vocation"]]["name"]
        effect_data = {k: s[k] for k in EFFECT_DATA_KEYS}
        rows.append("(" + ", ".join([
            q(key), q(s["display_name"]), q(s["spell_name"]), q(vocation_name),
            q(s["level_required"]), q(whole(s["mana_cost"], f"{key}.mana_cost")),
            q(whole(s["heal_amount"], f"{key}.heal_amount")),
            q(s["cast_type"]), q(s["element"]), q(s["cooldown"]), q(s["damage"]),
            q(json.dumps(effect_data, ensure_ascii=False)) + "::jsonb",
        ]) + ")")
    body = ",\n  ".join(rows)
    bonus_cols = ", ".join(SITE_BONUS_COLUMNS)
    bonus_zeros = ", ".join("0" for _ in SITE_BONUS_COLUMNS)
    return f"""-- 3. The {len(spells)} spells of the four vocations. Columns the site already has:
-- name (display name), spell_words (words said, "exori ico"), vocation, level,
-- mana, heal_min and heal_max (healing), "group" (cast type: target, area...) and
-- effect (element: fire, holy...). New: game_key, cooldown, damage and
-- effect_data (the rest; "order" is the place in the vocation lists).
-- The site's bonus_* columns are required, so a spell gets 0 in each.
insert into home_spells (
  game_key, name, spell_words, vocation, level, mana, heal_min, heal_max,
  "group", effect, cooldown, damage, effect_data, price, prem, status,
  {bonus_cols}
)
select v.game_key, v.name, v.spell_words, v.vocation, v.level, v.mana, v.heal, v.heal,
       v.cast_type, v.element, v.cooldown, v.damage, v.effect_data, 0, false, true,
       {bonus_zeros}
from (values
  {body}
) as v(game_key, name, spell_words, vocation, level, mana, heal, cast_type, element,
       cooldown, damage, effect_data)
on conflict (game_key) where game_key is not null do nothing;
"""


def talent_sql(talents):
    rows = []
    for position, n in enumerate(talents["nodes"]):
        rows.append("(" + ", ".join([
            q(n["id"]), q(TREE_KEY), q(position), q(n["title"]), q(n["desc"]), q(n["col"]), q(n["row"]),
            q(n["parent"] or None), q(n["level"]), q(n["cost"]), q(n["branch"]),
            q(json.dumps(n["bonus"], ensure_ascii=False)) + "::jsonb",
        ]) + ")")
    body = ",\n  ".join(rows)
    return f"""-- 4. The talent tree: its size and points per level, then its {len(talents["nodes"])} nodes.
-- The site has no talent tables, so these are new. parent is null for the first
-- node; bonus holds what the node gives.
insert into home_talent_tree (game_key, columns, rows, points_per_levels)
values ({q(TREE_KEY)}, {q(talents["columns"])}, {q(talents["rows"])}, {q(talents["points_per_levels"])})
on conflict (game_key) do nothing;

insert into home_talent_node (game_key, tree_key, game_order, title, description, col, row, parent_key, level, cost, branch, bonus)
values
  {body}
on conflict (game_key) do nothing;
"""


def sql(vocations, spells, talents):
    return f"""-- Vocations, spells and talents of the game in the home_* tables (phase 3 of the plan).
-- Generated by tools/content/build_vocations_spells_migration.py from the game's
-- vocation and spell files and data/talents/talent_tree.json.
-- Only adds nullable columns and new rows to home_vocation and home_spells, and
-- creates home_talent_tree and home_talent_node; no existing column or row
-- changes. home_vocation gets 6 columns and home_spells 4 (game_key, cooldown,
-- damage, effect_data); both reuse the columns they already have.
-- Undo: migrations/undo/009_undo.sql.

-- 1. New columns and tables.
-- home_vocation: what a new character of each vocation starts with, and the text
-- of the choosing screen (description keeps the site's title, "Knight"). The name
-- is already the game's key (knight, paladin...). Each character's own life and
-- mana stay in home_player (healthmax, manamax).
alter table home_vocation add column if not exists start_health double precision;
alter table home_vocation add column if not exists start_mana double precision;
alter table home_vocation add column if not exists mana_regeneration double precision;
alter table home_vocation add column if not exists movement_speed double precision;
alter table home_vocation add column if not exists defense double precision;
alter table home_vocation add column if not exists selection_text text;

-- home_spells: game_key is the game's name for the spell; null means "not a game spell".
alter table home_spells add column if not exists game_key varchar(64);
alter table home_spells add column if not exists cooldown double precision;
alter table home_spells add column if not exists damage double precision;
alter table home_spells add column if not exists effect_data jsonb;
create unique index if not exists home_spells_game_key_idx on home_spells (game_key) where game_key is not null;

create table if not exists home_talent_tree (
  game_key          varchar(32) primary key,
  columns           smallint    not null,
  rows              smallint    not null,
  points_per_levels smallint    not null
);

create table if not exists home_talent_node (
  game_key     varchar(64) primary key,
  tree_key     varchar(32)  not null references home_talent_tree (game_key),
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
drop table if exists home_talent_tree;
delete from home_spells where game_key is not null;
drop index if exists home_spells_game_key_idx;
alter table home_spells drop column if exists game_key, drop column if exists cooldown,
  drop column if exists damage, drop column if exists effect_data;
alter table home_vocation drop column if exists start_health, drop column if exists start_mana,
  drop column if exists mana_regeneration, drop column if exists movement_speed,
  drop column if exists defense, drop column if exists selection_text;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '009_vocations_spells_talents.sql';
commit;
"""


def talents_010_sql(talents):
    rows = []
    for position, n in enumerate(talents["nodes"]):
        if n["id"] not in NODES_ADDED_LATER:
            continue
        rows.append("(" + ", ".join([
            q(n["id"]), q(TREE_KEY), q(position), q(n["title"]), q(n["desc"]), q(n["col"]), q(n["row"]),
            q(n["parent"] or None), q(n["level"]), q(n["cost"]), q(n["branch"]),
            q(json.dumps(n["bonus"], ensure_ascii=False)) + "::jsonb",
        ]) + ")")
    body = ",\n  ".join(rows)
    return f"""-- Two talents that take the place of the old upgrades bought after a hunt
-- (the meta_menu screen): more experience from monsters and life regeneration.
-- Generated by tools/content/build_vocations_spells_migration.py from
-- data/talents/talent_tree.json. Only adds {len(rows)} rows to home_talent_node and
-- raises the content version; nothing that exists is changed or removed.
-- migrate runs each file inside its own transaction.

insert into home_talent_node (game_key, tree_key, game_order, title, description, col, row, parent_key, level, cost, branch, bonus)
values
  {body}
on conflict (game_key) do nothing;

insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
"""


def talents_010_undo_sql():
    keys = ", ".join(q(k) for k in sorted(NODES_ADDED_LATER))
    return f"""-- Undoes 010_talents_from_upgrades.sql. Run by hand only, never by migrate.
begin;
delete from home_talent_node where game_key in ({keys});
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '010_talents_from_upgrades.sql';
commit;
"""


def main():
    vocations, spells, talents = build()
    talents_009 = {**talents, "nodes": [n for n in talents["nodes"] if n["id"] not in NODES_ADDED_LATER]}
    SQL_OUT.write_text(sql(vocations, spells, talents_009), encoding="utf-8")
    UNDO_OUT.write_text(undo_sql(), encoding="utf-8")
    SQL_010_OUT.write_text(talents_010_sql(talents), encoding="utf-8")
    UNDO_010_OUT.write_text(talents_010_undo_sql(), encoding="utf-8")
    FIXTURE_OUT.parent.mkdir(parents=True, exist_ok=True)
    # What /content sends: spells keyed by game key, without the generator's helper fields.
    content_spells = {k: {f: v for f, v in s.items() if f not in ("order", "file")} for k, s in spells.items()}
    content = {"vocations": vocations, "spells": content_spells, "talents": talents}
    FIXTURE_OUT.write_text(json.dumps(content, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(vocations)} vocations, {len(spells)} spells, {len(talents['nodes'])} talent nodes")


if __name__ == "__main__":
    main()
