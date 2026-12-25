"""Writes the support and the supreme spells of tools/content/data/tibia_spells_support.json
(the list sent in tibia_spells_completo_2.zip) to the game. Run from the repository root:

    python3 tools/content/support_and_supremes_from_zip.py

It writes the .tres of each spell and the spells list of each vocation:

- abilities/spells/shared/       the support every vocation has. The list names two
  vocations for them, but asks for them in the supreme spells of all four.
- abilities/spells/<vocation>/   its field (Utori) and its supreme spells

What the list gives is kept: the names, the levels, what each star does, the damage
(average of the range x DAMAGE_SCALE, as for the attacks) and which attack and which
support make each supreme spell. The numbers it leaves out are in the tables below:

- a supreme spell has no recharge in the list. Here it is the one that makes it worth
  about 100 damage a second on a group, or 200 on a single enemy, whatever its size;
- the damage of the fields and of the companion at one star.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import spells_from_zip as attacks  # noqa: E402
from build_vocations_spells_migration import read_tres  # noqa: E402

ROOT = attacks.ROOT
DATA = ROOT / "tools/content/data/tibia_spells_support.json"
FIELD, PASSIVE, SUMMON = 8, 9, 10

# What each star of a support spell adds. "Boons" (SpellBoons) are on from the
# moment the spell is learned; star 1 gives the first number and each other star adds.
BOONS = {
    "Utito Tempo": ("power", [0.2, 0.2, 0.2, 0.2, 0.2]),
    # 20% of the damage that is left each time: five times 20% of all of it would be no damage at all.
    "Utamo Tempo": ("protection", [0.2, 0.16, 0.128, 0.1024, 0.0819]),
    "Utani Hur": ("haste", [0.02, 0.02, 0.02, 0.02, 0.02]),
    "Utura": ("regeneration", [0.5, 0.1, 0.1, 0.15, 0.15]),
    "XP Boost": ("experience", [0.08, 0.07, 0.05, 0.05, 0.05]),
    # Doubled, doubled, half as much again and 30% more, over 1.5 times the usual reach.
    "Auto Loot": ("pickup", [0.5, 1.5, 3.0, 3.0, 2.7]),
    # Steps of 2% more items; the server rolls them (LOOT_RULES.fortune).
    "Wealth Duplex": ("fortune", [1.0, 1.0, 1.0, 1.0, 1.0]),
}
EXURA = {"cooldown": 6.0, "heal_share": 0.06, "stars": [
    {"cooldown": 1.0, "heal": 0.1}, {"cooldown": 1.0}, {"heal": 0.2}, {"cooldown": 1.0, "heal": 0.3}]}
COMPANION = {"damage": 30.0, "cooldown": 1.5, "speed": 90.0, "radius": 220.0, "stars": [
    {"damage": 0.1}, {"speed": 0.1}, {"damage": 0.2}, {"speed": 0.2}]}
FIELD_NUMBERS = {"damage": 14.0, "cooldown": 8.0, "radius": 72.0, "duration": 8.0, "stars": [
    {"damage": 0.1}, {"area": 0.2}, {"damage": 0.1}, {"area": 0.2}]}
# list name -> (recharge, area, what else is not the default)
SUPREMES = {
    "Exori Gran": (2.0, 140.0, {}), "Exori Gran Mas San": (2.0, 140.0, {}),
    "Exevo Gran Frigo Hur": (2.0, 140.0, {}), "Exevo Gran Vis Lux": (2.0, 140.0, {}),
    "Exevo Gran Ulus Tera": (2.0, 140.0, {}), "Exevo Tempo Gran Mas San": (2.0, 140.0, {}),
    "Exori Gran Mas": (3.0, 160.0, {}), "Exevo Gran Mas San": (3.0, 160.0, {}), "Exori Gran Min": (3.0, 150.0, {}),
    "Exevo Ultra Mas Flam": (4.0, 180.0, {}), "Exevo Ultra Mas Frigo": (4.0, 180.0, {}), "Exevo Ultra Mas Vis": (4.0, 180.0, {}),
    "Exori Gran Ico": (4.0, 140.0, {}), "Exori Gran Amp Kor": (2.0, 180.0, {"chain_jumps": 8}),
    "Exori Gran Con": (2.0, 28.0, {}), "Exori Gran Flam": (2.0, 28.0, {}), "Exori Gran Moe Ico": (2.0, 28.0, {}),
    "Exori Gran Mort": (2.0, 28.0, {}), "Exori Gran Tera": (2.0, 28.0, {}),
    "Exori Gran Hur": (1.0, 28.0, {"projectile_count": 5}), "Exori Gran San": (1.0, 28.0, {"projectile_count": 5}),
    "Exori Gran Frigo": (1.0, 28.0, {"projectile_count": 5}), "Exori Gran Vis": (1.0, 28.0, {"projectile_count": 5}),
    "Utori Gran Kor": (8.0, 110.0, {}), "Utori Gran Mort": (8.0, 110.0, {}),
    "Utori Gran Pox": (8.0, 110.0, {}), "Utori Gran San": (8.0, 110.0, {}),
    "Utevo Gran Res": (1.5, 260.0, {"projectile_speed": 130.0}),
}
KINDS = {"AREA": attacks.AREA, "RANGE": attacks.PROJECTILE, "CHAIN": attacks.CHAIN,
         "GRENADE": attacks.GRENADE, "AREA_LOOP": FIELD, "SUMMON": SUMMON}
DURATIONS = {attacks.AREA: 0.3, attacks.PROJECTILE: 1.2, attacks.CHAIN: 2.4, attacks.GRENADE: 3.2, FIELD: 8.0, SUMMON: 0.5}
# These came first with names of their own; the files keep them.
FILES = {
    "Utori Kor": "laminas_em_volta", "Exori Gran": "furacao_de_aco", "Exori Gran Mas": "terra_partida",
    "Utori San": "circulo_de_flechas", "Exori Gran Mas San": "juizo_de_luz", "Exori Gran Con": "chuva_de_flechas",
    "Utori Mort": "punhos_de_forca", "Exevo Gran Vis Lux": "tempestade_sombria", "Exori Gran Mort": "colheita_de_almas",
    "Utori Pox": "espinhos_do_chao", "Exevo Gran Frigo Hur": "era_do_gelo", "Exevo Gran Ulus Tera": "furia_da_mata",
}


def texts_of(entry):
    flat = entry["efeitos_de_power_up"].replace("\n", " ")
    return [part.split(":", 1)[1].strip() for part in flat.split("⭐") if part.strip()]


def path_of(name, folder, shared_word=False):
    stem = FILES.get(name, name.lower().replace(" ", "_") + ("_paladin" if shared_word else ""))
    return f"abilities/spells/{folder}/{stem}.tres"


def average(entry):
    return round(sum(attacks.parse_range(entry["dano"])) / 2.0 * attacks.DAMAGE_SCALE, 1)


def support(entry):
    """The numbers of a support spell, under the names of SpellData, and its stars."""
    name = entry["nome"]
    if name in BOONS:
        boon, steps = BOONS[name]
        return {"cast_type": PASSIVE, "boons": {boon: steps[0]}}, [{boon: step} for step in steps[1:]]
    if name == "Exura":
        return {"cast_type": 0, "cooldown": EXURA["cooldown"], "heal_share": EXURA["heal_share"], "duration": 0.2}, EXURA["stars"]
    if name == "Utevo Res":
        return {"cast_type": SUMMON, "damage": COMPANION["damage"], "cooldown": COMPANION["cooldown"],
                "projectile_speed": COMPANION["speed"], "area_radius": COMPANION["radius"]}, COMPANION["stars"]
    n = FIELD_NUMBERS
    return {"cast_type": FIELD, "damage": n["damage"], "cooldown": n["cooldown"], "duration": n["duration"],
            "area_radius": n["radius"]}, n["stars"]


def supreme(entry):
    cooldown, area, more = SUPREMES[entry["nome"]]
    kind = KINDS[entry["tipo"]]
    numbers = {"cast_type": kind, "damage": average(entry), "cooldown": cooldown, "duration": DURATIONS[kind], "area_radius": area}
    if kind == attacks.PROJECTILE:
        numbers["projectile_speed"] = 420.0
    return {**numbers, **more}


def value_text(value):
    if isinstance(value, dict):
        return "{" + ", ".join(f'"{k}": {attacks.gd_value(v)}' for k, v in value.items()) + "}"
    return str(value)


def write_spell(path, words, name, level, element, texts, numbers, stars=(), grows=()):
    """`grows`: the paths of the spell a supreme one takes the place of and of the one it needs."""
    folder, stem = path.split("/")[-2], Path(path).stem
    links = "".join(f'[ext_resource type="Resource" path="res://{p}" id="{i}"]\n' for p, i in zip(grows, ("4_from", "5_with")))
    lines = [f"{key} = {value_text(value)}" for key, value in numbers.items() if key != "boons"]
    if "boons" in numbers:
        lines.append(f'boons = Dictionary[String, float]({value_text(numbers["boons"])})')
    quoted = ", ".join(json.dumps(t, ensure_ascii=False) for t in texts)
    lines.append(f"power_ups = PackedStringArray({quoted})")
    if stars:
        lines.append(f"star_effects = Array[Dictionary]([{', '.join(value_text(s) for s in stars)}])")
    lines += ['effect_scene = ExtResource("2_effect")', 'icon = ExtResource("icon_tex")']
    lines += [f'{key} = ExtResource("{i}")' for key, i, _ in zip(("evolves_from", "evolves_with"), ("4_from", "5_with"), grows)]
    (ROOT / path).parent.mkdir(parents=True, exist_ok=True)
    (ROOT / path).write_text(f'''[gd_resource type="Resource" script_class="SpellData" load_steps={4 + len(grows)} format=3]

[ext_resource type="Script" path="res://abilities/base/spell_data.gd" id="1_script"]
[ext_resource type="PackedScene" path="res://abilities/base/spell_effect.tscn" id="2_effect"]
[ext_resource type="Texture2D" path="res://abilities/spells/{folder}/icons/{stem}.png" id="icon_tex"]
{links}
[resource]
script = ExtResource("1_script")
spell_name = "{words}"
display_name = "{name}"
level_required = {level}
element = {element}
''' + "\n".join(lines) + "\n", encoding="utf-8")


def spell_path(name, folders):
    """The file of a spell a supreme one asks for, in the first of these folders that has it."""
    for folder in folders:
        for path in (path_of(name, folder), path_of(name, folder, True)):
            if (ROOT / path).exists():
                return path
    sys.exit(f"no {name} in {folders}")


def write_support(entries):
    """The paths of the shared spells and, by vocation, of its field."""
    shared, fields = [], {}
    for e in entries:
        who = [v.lower() for v in e["vocao"].split()]
        folder = "shared" if len(who) > 1 else who[0]
        path = path_of(e["nome"], folder)
        numbers, stars = support(e)
        write_spell(path, e["nome"].lower(), e["nome"], attacks.LEVEL_OF_TIER[int(e["nvel"])], 0, texts_of(e), numbers, stars)
        if folder == "shared":
            shared.append(path)
        else:
            fields[folder] = path
    return shared, fields


def write_supremes(entries, vocation):
    """The paths of the supreme spells of a vocation, or of the ones all share."""
    paths = []
    for e in entries:
        who = [v.lower() for v in e["vocao"].split()]
        common = e["nome"].startswith("Utevo")
        if common != (vocation == "shared") or not common and vocation not in who:
            continue
        both = len(who) > 1 and vocation == "paladin"
        replaced, partner = e["prrequisitos_combo"].split("\n")
        # The support is always a shared one; the knight has old spells with the same names.
        grows = [spell_path(replaced, (vocation, "shared")), spell_path(partner, ("shared",))]
        level = max(int(read_tres(ROOT / p)[1].get("level_required", "1")) for p in grows)
        path = path_of(e["nome"], vocation, both)
        element = 0 if e["nome"].startswith("Utori") else attacks.element_of(e["nome"])
        write_spell(path, e["nome"].lower() + (" paladin" if both else ""), e["nome"], level, element, texts_of(e), supreme(e), grows=grows)
        paths.append(path)
    return paths


def main():
    entries = json.loads(DATA.read_text(encoding="utf-8"))
    support_entries = [e for e in entries if e["category"] == "Magias de Suporte"]
    supreme_entries = [e for e in entries if e["category"] == "Magias Supremas"]
    shared, fields = write_support(support_entries)
    shared += write_supremes(supreme_entries, "shared")
    for vocation in attacks.VOCATIONS:
        own = write_supremes(supreme_entries, vocation)
        kept = [f"abilities/spells/{vocation}/{stem}.tres" for stem in attack_stems(vocation)]
        attacks.write_vocation(vocation, kept + [fields[vocation]] + own + shared)
        print(f"{vocation}: {len(kept)} attacks, 1 field, {len(own)} supreme spells and {len(shared)} shared")


def attack_stems(vocation):
    """The attacks of the vocation: what the first list gave, in its order."""
    listed = json.loads(attacks.DATA.read_text(encoding="utf-8"))
    mine = [e for e in listed if vocation in e["vocao"].lower().split()]
    mine.sort(key=lambda e: e["nome"] != attacks.STARTER[vocation])
    return [attacks.stem_of(e["nome"], vocation, e["vocao"].split()) for e in mine]


if __name__ == "__main__":
    main()
