"""Applies the attack spells of tools/content/data/tibia_spells.json (the
"Tibia Chronicles" list sent in tibia_spells_completo.zip) to the game.
Run from the repository root:

    python3 tools/content/spells_from_zip.py

For every attack spell of the list it writes, for each vocation that has it:

- abilities/spells/<vocation>/<stem>.tres      the SpellData
- abilities/spells/<vocation>/icons/<stem>.png the icon (32x32 of the zip, scaled to 64x64)
- the vocation's spells list in entities/player/vocations/<vocation>.tres
- its look in abilities/base/spell_visuals.gd

Heals and buffs (spells without damage) stay as they are, after the attacks.
Attack spells that the list does not have are taken out of the vocation's list
(their files stay on disk, unused). Then run
build_vocations_spells_migration.py's fixture step (see --fixture below).

What the list gives: name, vocation, kind (AREA, RANGE, WAVE-like text,
GRENADE, CHAIN), damage range, recharge and tier (nvel). What it does not give,
and is decided here (all in the tables below, so they are easy to retune):
element, radius, speed, mana (stage spells cost none) and the look.
Damage = average of the range x DAMAGE_SCALE, because the game's enemies were
balanced for bigger numbers than the list's.

The star "power-ups" of the list are the improvements of each spell in a stage:
star 1 is learning it, stars 2 to 5 are its four picks, in the list's order.
parse_stars() turns each star's text into SpellData.star_effects (more damage,
less recharge, extra shots, faster shots, extra chain hits); a text it does not
know stops the script, so nothing of the list is lost silently.
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "tools/content/data/tibia_spells.json"
ICONS = ROOT / "tools/content/data"
VOCATIONS = ["knight", "paladin", "sorcerer", "druid"]

DAMAGE_SCALE = 4.0
# nvel 0 is the first tier, nvel 2 the second; the game has levels 1 and 8.
LEVEL_OF_TIER = {0: 1, 2: 8}
# SpellData.CastType and Element, as numbers.
TARGET, AREA, WAVE, PROJECTILE, BUFF, STANCE, CHAIN, GRENADE = range(8)
PHYSICAL, FIRE, ENERGY, ICE, EARTH, HOLY, DEATH = range(7)
ELEMENT_OF_WORD = {"frigo": ICE, "flam": FIRE, "vis": ENERGY, "tera": EARTH, "san": HOLY, "mort": DEATH}
# The list says "wave in front"; the game's wave grows out of the caster.
WAVES = {"Exevo Frigo Hur", "Exevo Vis Lux"}
# The first (basic) spell of each vocation: it starts every stage.
STARTER = {"knight": "Exori Hur", "paladin": "Exori San", "sorcerer": "Exori Vis", "druid": "Exori Frigo"}
# A spell that two vocations have is saved once for each; the second one gets this ending.
SHARED_SUFFIX = {"paladin": "_paladin"}
# ... and its words and title say so too: words are the key of its look and the DB title is unique.
SHARED_WORDS = {"paladin": " paladin"}
SHARED_TITLE = {"paladin": " (Paladin)"}

# Look of each spell (see abilities/base/spell_visuals.gd for the keys).
LOOKS = {
    "Exori": {"cls": "knight", "ring": "slash", "turn": True, "center": "slash_hit"},
    "Exori Min": {"cls": "knight", "ring": "slash", "turn": True, "center": "slash_hit"},
    "Exori Mas": {"cls": "knight", "ring": "rock", "center": "fx/steel_blast"},
    "Exori Ico": {"cls": "knight", "projectile": "orbit_blade", "hit": "fx/steel_impact"},
    "Exori Hur": {"cls": "knight", "projectile": "orbit_blade", "hit": "fx/steel_impact"},
    "Exori Amp Kor": {"cls": "knight", "strike": "cross_slash", "hit": "slash_hit"},
    "Exori San": {"cls": "paladin", "projectile": "holy_star", "hit": "fx/holy_hit"},
    "Exori Con": {"cls": "paladin", "projectile": "fx/steel_projectile", "hit": "fx/steel_impact"},
    "Exevo Mas San": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
    "Exori Mas San": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
    "Exori Min@paladin": {"cls": "paladin", "ring": "orbit_arrow", "turn": True, "center": "spear_hit"},
    "Exevo Tempo Mas San": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
    "Exori Vis": {"cls": "sorcerer", "projectile": "fx/spark_orb", "hit": "fx/thunder_burst"},
    "Exori Flam": {"cls": "sorcerer", "projectile": "fx/fireball", "hit": "fx/fire_burst"},
    "Exori Mort": {"cls": "sorcerer", "projectile": "fx/void_projectile", "hit": "fx/void_blast"},
    "Exevo Vis Lux": {"cls": "sorcerer", "ring": "fx/crackle", "center": "fx/storm_ring"},
    "Exevo Gran Mas Vis": {"cls": "sorcerer", "ring": "fx/crackle", "center": "fx/thunder_burst"},
    "Exevo Gran Mas Flam": {"cls": "sorcerer", "ring": "fx/flame_pillar", "center": "fx/fire_explosion"},
    "Exori Frigo": {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter"},
    "Exori Tera": {"cls": "druid", "projectile": "earth_glob", "hit": "fx/acid_splash"},
    "Exori Moe Ico": {"cls": "druid", "projectile": "icicle", "hit": "fx/ice_burst"},
    "Exevo Frigo Hur": {"cls": "druid", "ring": "fx/ice_spikes", "center": "fx/frost_nova"},
    "Exevo Gran Mas Frigo": {"cls": "druid", "ring": "fx/ice_spikes", "center": "fx/ice_burst"},
    "Exevo Ulus Tera": {"cls": "druid", "ring": "vine", "center": "fx/poison_cloud"},
}


# What each sentence of a star does. Checked in order; each match is cut out
# of the text before the next pattern runs.
STAR_PATTERNS = [
    (r"Aumenta a velocidade e dano dos disparos em (\d+)%", lambda n: {"speed": n / 100, "damage": n / 100}),
    (r"Aumenta a velocidade dos disparos em (\d+)%", lambda n: {"speed": n / 100}),
    (r"Aumenta o? ?dano em (\d+)%", lambda n: {"damage": n / 100}),
    (r"Tempo de recarga -(\d+) segundos?", lambda n: {"cooldown": float(n)}),
    (r"\+(\d+) disparos? adiciona(?:l|is)", lambda n: {"projectiles": n}),
    (r"\+(\d+) acertos? adiciona(?:l|is)", lambda n: {"chain_hits": n}),
]


def parse_stars(text):
    """The list's star texts: (texts of stars 1-5, effects of stars 2-5)."""
    flat = re.sub(r"\s+", " ", text).strip()
    parts = [p.strip() for p in re.split(r"⭐ ?\d ?: ?", flat) if p.strip()]
    if len(parts) != 5:
        sys.exit(f"expected 5 stars, got {len(parts)}: {text!r}")
    effects = []
    for part in parts[1:]:
        rest, effect = part, {}
        for pattern, make in STAR_PATTERNS:
            for m in list(re.finditer(pattern, rest)):
                for key, value in make(int(m.group(1))).items():
                    effect[key] = effect.get(key, 0) + value
            rest = re.sub(pattern, "", rest)
        if rest.strip():
            sys.exit(f"star text not understood: {rest.strip()!r} in {part!r}")
        effects.append(effect)
    return parts, effects


def gd_value(v):
    return str(v) if isinstance(v, int) else repr(round(float(v), 4))


def star_lines(s):
    texts = ", ".join('"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"' for x in s["star_texts"])
    dicts = ", ".join("{" + ", ".join(f'"{k}": {gd_value(v)}' for k, v in sorted(e.items())) + "}" for e in s["star_effects"])
    return f"power_ups = PackedStringArray({texts})\nstar_effects = Array[Dictionary]([{dicts}])\n"


def stem_of(name, vocation, vocations):
    stem = name.lower().replace(" ", "_")
    if len(vocations) > 1 and vocation in SHARED_SUFFIX:
        stem += SHARED_SUFFIX[vocation]
    return stem


def element_of(name):
    for word in name.lower().split():
        if word in ELEMENT_OF_WORD:
            return ELEMENT_OF_WORD[word]
    return PHYSICAL


def parse_range(text):
    low, _, high = text.partition("-")
    return float(low), float(high)


def spec(entry, vocation):
    """Everything the game needs to know about one spell of the list."""
    name = entry["nome"]
    vocations = [v.lower() for v in entry["vocao"].split()]
    low, high = parse_range(entry["dano"])
    cooldown = float(entry["recarga"].rstrip("s"))
    kind = entry["tipo"]
    out = {
        "name": name,
        "words": name.lower() + (SHARED_WORDS.get(vocation, "") if len(vocations) > 1 else ""),
        "display": name + (SHARED_TITLE.get(vocation, "") if len(vocations) > 1 else ""),
        "stem": stem_of(name, vocation, vocations),
        "damage": float(round((low + high) / 2.0 * DAMAGE_SCALE)),
        "cooldown": cooldown,
        "level": LEVEL_OF_TIER[int(entry["nvel"])],
        "element": element_of(name),
        "mana": float(round(10 + cooldown * 6)),
        "radius": 48.0, "duration": 0.5, "speed": 300.0,
    }
    if kind == "RANGE":
        out.update(cast=PROJECTILE, radius=28.0, duration=1.2, speed=320.0)
    elif kind == "GRENADE":
        # Blows up 3 s after landing (SpellEffect.GRENADE_FUSE), so it lives a little longer.
        out.update(cast=GRENADE, radius=100.0, duration=3.2)
    elif kind == "CHAIN":
        # radius is how far it can jump from one enemy to the next.
        out.update(cast=CHAIN, radius=150.0, duration=1.4)
    elif name in WAVES:
        out.update(cast=WAVE, radius=120.0, duration=0.5)
    else:
        # Rings are smaller than the old 160-180 ones: they covered half the screen.
        radius = 90.0 if cooldown <= 4 else 105.0 if cooldown <= 8 else 120.0
        out.update(cast=AREA, radius=radius, duration=0.3)
    out["star_texts"], out["star_effects"] = parse_stars(entry["efeitos_de_power_up"])
    look_key = name + "@" + vocation if (name + "@" + vocation) in LOOKS else name
    out["look"] = LOOKS[look_key]
    return out


def tres_text(vocation, s):
    stem = s["stem"]
    return f'''[gd_resource type="Resource" script_class="SpellData" load_steps=4 format=3]

[ext_resource type="Script" path="res://abilities/base/spell_data.gd" id="1_script"]
[ext_resource type="PackedScene" path="res://abilities/base/spell_effect.tscn" id="2_effect"]
[ext_resource type="Texture2D" path="res://abilities/spells/{vocation}/icons/{stem}.png" id="icon_tex"]

[resource]
script = ExtResource("1_script")
spell_name = "{s["words"]}"
display_name = "{s["display"]}"
mana_cost = {s["mana"]}
cooldown = {s["cooldown"]}
damage = {s["damage"]}
level_required = {s["level"]}
cast_type = {s["cast"]}
element = {s["element"]}
effect_scene = ExtResource("2_effect")
duration = {s["duration"]}
area_radius = {s["radius"]}
projectile_speed = {s["speed"]}
icon = ExtResource("icon_tex")
''' + star_lines(s)


def write_icon(vocation, s, entry):
    src = ICONS / entry["image_path"].replace("images/", "spell_icons/")
    dst = ROOT / f"abilities/spells/{vocation}/icons/{s['stem']}.png"
    Image.open(src).convert("RGBA").resize((64, 64), Image.NEAREST).save(dst)


def read_support(vocation):
    """The spells of the vocation that deal no damage, in their current order: they stay."""
    path = ROOT / f"entities/player/vocations/{vocation}.tres"
    text = path.read_text(encoding="utf-8")
    refs = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*?path="([^"]+)"[^\]]*?id="([^"]+)"\]', text)}
    ids = re.findall(r'ExtResource\("([^"]+)"\)', re.search(r"^spells = .*$", text, re.M).group(0).split("(", 1)[1])
    keep = []
    for i in ids:
        stem = Path(refs[i]).stem
        spell = (ROOT / f"abilities/spells/{vocation}/{stem}.tres").read_text(encoding="utf-8")
        damage = re.search(r"^damage = ([0-9.]+)", spell, re.M)
        if damage is None or float(damage.group(1)) <= 0.0:
            keep.append(stem)
    return keep


def write_vocation(vocation, attack_stems, support_stems):
    path = ROOT / f"entities/player/vocations/{vocation}.tres"
    text = path.read_text(encoding="utf-8")
    stems = attack_stems + support_stems
    ids = {stem: f"{i + 3}_{stem}" for i, stem in enumerate(stems)}
    lines = [l for l in text.splitlines() if not re.match(r'\[ext_resource type="Resource" path="res://abilities/spells/', l)]
    at = next(i for i, l in enumerate(lines) if 'id="2_spell_script"' in l) + 1
    new = [f'[ext_resource type="Resource" path="res://abilities/spells/{vocation}/{stem}.tres" id="{ids[stem]}"]' for stem in stems]
    lines[at:at] = new
    refs = ", ".join(f'ExtResource("{ids[stem]}")' for stem in stems)
    lines = [f'spells = Array[ExtResource("2_spell_script")]([{refs}])' if l.startswith("spells = ") else l for l in lines]
    ext_count = sum(1 for l in lines if l.startswith("[ext_resource"))
    lines[0] = re.sub(r"load_steps=\d+", f"load_steps={ext_count + 1}", lines[0])
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def look_line(name, look):
    items = []
    for key in ("cls", "ring", "turn", "projectile", "strike", "hit", "center", "aura", "plus"):
        if key in look:
            value = "true" if look[key] is True else f'"{look[key]}"'
            items.append(f'"{key}": {value}')
    return f'\t"{name}": {{{", ".join(items)}}},'


def write_looks(per_vocation):
    path = ROOT / "abilities/base/spell_visuals.gd"
    text = path.read_text(encoding="utf-8")
    head, rest = text.split("const LOOKS := {\n", 1)
    block, tail = rest.split("\n}\n", 1)
    sections, current = {}, None
    comments = {}
    for line in block.splitlines():
        m = re.match(r"\t# (\w+):", line)
        if m:
            current = m.group(1).lower()
            comments[current] = line
            sections[current] = []
        else:
            sections[current].append(line)
    out = []
    for vocation in VOCATIONS:
        out.append(comments[vocation])
        attacks = {n for n, _ in per_vocation.get(vocation, [])}
        # Support spells keep their line; every old attack line goes.
        keep = [l for l in sections[vocation] if re.match(r'\t"([^"]+)"', l)
                and re.match(r'\t"([^"]+)"', l).group(1) in per_vocation["_support"][vocation]]
        out += [look_line(n, look) for n, look in per_vocation.get(vocation, [])]
        out += keep
    path.write_text(head + "const LOOKS := {\n" + "\n".join(out) + "\n}\n" + tail, encoding="utf-8")


def main():
    entries = json.loads(DATA.read_text(encoding="utf-8"))
    per_vocation = {"_support": {}}
    summary = {}
    for vocation in VOCATIONS:
        mine = [e for e in entries if vocation in [v.lower() for v in e["vocao"].split()]]
        mine.sort(key=lambda e: (e["nome"] != STARTER[vocation]))  # the basic spell first
        specs = []
        for e in mine:
            s = spec(e, vocation)
            specs.append(s)
            (ROOT / f"abilities/spells/{vocation}/{s['stem']}.tres").write_text(tres_text(vocation, s), encoding="utf-8")
            write_icon(vocation, s, e)
        support = read_support(vocation)
        write_vocation(vocation, [s["stem"] for s in specs], support)
        per_vocation[vocation] = [(s["words"], s["look"]) for s in specs]
        per_vocation["_support"][vocation] = {
            re.search(r'spell_name = "([^"]+)"', (ROOT / f"abilities/spells/{vocation}/{st}.tres").read_text(encoding="utf-8")).group(1)
            for st in support}
        summary[vocation] = (len(specs), len(support))
    write_looks(per_vocation)
    for vocation, (a, b) in summary.items():
        print(f"{vocation}: {a} attacks, {b} support")


if __name__ == "__main__":
    sys.exit(main())
