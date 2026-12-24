#!/usr/bin/env python3
"""Builds the item list (items/data/items.json) from the item sheet Fabio sent (data/items/item_sheet.json, 324 rows).

    python3 tools/items/build_items_from_sheet.py

- Equipment and materials come from the sheet. The 5 rows that are not items
  (Experiência, Ouro, Dust and the two keys) are left out.
- Potions, rope and torch are not in the sheet, so they come from
  tools/items/build_items.py.
- The sheet has no price, rarity or description: price and rarity come from the
  item's level (see price_for and rarity_for). Its "dust" is kept as is.
- The icons come from import_icon_sheets.py: the sheet's pictures are not used.
  Without its icon a new item shows nothing.
"""
import json
import os
import re
import sys
import unicodedata

HERE = os.path.dirname(__file__)
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import build_items as old  # noqa: E402

SHEET = os.path.join(ROOT, "data", "items", "item_sheet.json")

NOT_ITEMS = {"Experiência", "Ouro", "Dust", "Chave de Prata", "Chave Dourada"}
# Sheet slot -> the game's item type.
TYPE = {
    "SWORD": "sword", "AXE": "axe", "CLUB": "club",
    "BOW": "distance", "CROSSBOW": "distance", "SPEAR": "distance", "STAR": "distance",
    "ARROW": "ammo", "BOLT": "ammo", "WAND": "wand", "ROD": "rod",
    "SHIELD": "shield", "BOOK": "spellbook", "HELMET": "head", "ARMOR": "body",
    "LEGS": "legs", "BOOTS": "boots", "NECKLACE": "amulet", "RING": "ring",
    "BACKPACK": "backpack", "TRINKET": "trinket", "": "material",
}
SLOT = dict(old.SLOT, trinket="trinket", material="")
# The element of each number of "protections", which the sheet doesn't say.
with open(os.path.join(ROOT, "data", "items", "protection_elements.json"), encoding="utf-8") as f:
    PROTECTS = json.load(f)
# The element of the weapons whose damage type the sheet leaves empty.
with open(os.path.join(ROOT, "data", "items", "weapon_elements.json"), encoding="utf-8") as f:
    WEAPON_ELEMENTS = json.load(f)
VOCATIONS = {"KNIGHT": "knight", "PALADIN": "paladin", "SORCERER": "sorcerer", "DRUID": "druid"}
# The stages by their look. Each new material drops in one stage of its
# element, in turn, so a won hunt brings one or two kinds, not a bag full.
STAGES = {
    "fire": ["lich_inferno", "forja_vulcanica", "campo_de_cinzas"],
    "ice": ["ice_caverns", "caverna_de_cristal"],
    "energy": ["cidadela_celeste", "salao_das_estatuas"],
    "earth": ["dark_forest", "bosque_dos_cogumelos", "poison_swamp", "mina_abandonada"],
    "holy": ["praca_da_capela", "nave_da_catedral", "claustro_dos_monges"],
    "death": ["forgotten_crypt", "catedral_profanada", "porto_naufragado"],
    "physical": ["ancient_ruins", "oasis_das_dunas"],
}
# The 6 old materials of the enchantments and the new one that takes each
# one's place: in the recipes, in the bags and in the stages they dropped in.
MATERIALS = {
    "brasa_eterna": "cristal_flamejante",
    "presa_afiada": "marfim_afiado",
    "fragmento_de_granito": "cerne_petreo",
    "cristal_do_eco": "quitina_refrataria",
    "seiva_rubra": "seiva_apodrecida",
    "po_de_osso_bento": "calice_abencoado",
}
# Values changed for the balance between the vocations (migration 042), in place
# of the sheet's.
BALANCED = {
    "espada_basica": {"attack": 20},
    "maca": {"attack": 20},
    "espada_de_espinho": {"attack": 21, "defense": 13},
    "flecha_basica": {"attack": 24},
    "virote_basico": {"attack": 24},
    "varinha_basica": {"attack": 22},
    "varinha_da_alma": {"attack": 28},
    "varinha_magica_nobre": {"attack": 33},
    "varinha_do_dragao": {"attack": 39},
    "varinha_do_trovao": {"attack": 51},
    "cajado_basico": {"attack": 22},
    "cajado_da_alma": {"attack": 28},
    "cajado_magico_nobre": {"attack": 32},
    "cajado_de_gelo": {"attack": 39},
    "cajado_necrotico": {"attack": 49},
    "cajado_tempestade_de_gelo": {"attack": 56},
}
OLD_ITEMS = os.path.join(ROOT, "items", "data", "items.json")
MAPPING = os.path.join(ROOT, "data", "items", "old_to_new.json")
WEARS = old.WEARS
DURABILITY = old.DURABILITY


def key_for(name, taken):
    plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode()
    key = re.sub(r"[^a-z0-9]+", "_", plain.lower()).strip("_")
    base, n = key, 2
    while key in taken:
        key, n = f"{base}_{n}", n + 1
    return key


def num(raw):
    raw = str(raw).strip()
    return int(raw) if re.fullmatch(r"\d+", raw) else None


def rarity_for(level):
    if level < 10:
        return "common"
    if level < 30:
        return "uncommon"
    if level < 60:
        return "rare"
    if level < 150:
        return "epic"
    return "legendary"


def price_for(level):
    """About what the old list asked at the same level (60 at 1, 9000 at 45, 40000 at 80)."""
    return max(20, int(round((5 * level * level + 20) / 5.0)) * 5)


def element_of(name):
    n = name.lower()
    for words, element in (
        (("fogo", "flam", "ígne", "brasa", "chama", "inferno", "magma", "lava", "sol"), "fire"),
        (("gelo", "glacial", "congel", "neve", "frio", "geada"), "ice"),
        (("energ", "elétric", "raio", "tempest", "trov", "rúnic"), "energy"),
        (("terra", "telúr", "lama", "pétre", "terros", "veneno", "musgo"), "earth"),
        (("sagrad", "divin", "abençoad", "consagrad", "santo", "celest", "luz"), "holy"),
        (("morte", "necr", "profan", "alma", "putref", "sombr", "osso", "apodrec"), "death"),
    ):
        if any(w in n for w in words):
            return element
    return "physical"


def convert(row, key):
    kind = TYPE[row["slot"]]
    level = num(row["level"]) or 1
    rarity = rarity_for(level)
    entry = {
        "name": row["name"],
        "type": kind,
        "slot": SLOT[kind],
        "rarity": rarity,
        "level": level,
        "vocations": [VOCATIONS[v] for v in row["vocation"].split() if v in VOCATIONS],
        "price": price_for(level) if kind != "material" else 0,
        "desc": "",
    }
    entry["sell"] = max(1, round(entry["price"] * 0.25)) if kind != "material" else 10
    attack, defense, distance = num(row["attack"]), num(row["defense"]), num(row["distance"])
    if attack is not None:
        entry["attack"] = attack
    if key in WEAPON_ELEMENTS:
        entry["element"] = WEAPON_ELEMENTS[key]
    if defense is not None:
        # Weapons and shields defend; the rest is armor.
        entry["defense" if kind in ("sword", "axe", "club", "distance", "shield", "spellbook") else "armor"] = defense
    if distance is not None:
        entry["range"] = distance
    bonus = []
    if num(row["life"]) is not None:
        bonus.append(f"+{num(row['life'])} vida")
    if num(row["bonus"]) is not None:
        bonus.append(f"+{num(row['bonus'])} habilidade")
    if num(row["speed"]) is not None:
        entry["speed"] = num(row["speed"])
        bonus.append(f"+{num(row['speed'])} velocidade")
    if bonus:
        entry["bonus"] = ", ".join(bonus)
    protection = re.sub(r"\s+", " ", row["protections"]).strip()
    if protection not in ("", "-"):
        entry["protection"] = protection
        entry["protects"] = dict(zip(PROTECTS[key], map(int, re.findall(r"-?\d+", protection))))
    if num(row["imbuement_slots"]) is not None:
        entry["imbuement_slots"] = num(row["imbuement_slots"])
    if num(row["dust"]) is not None:
        entry["dust"] = num(row["dust"])
    if kind == "ammo":
        entry["stack"] = 100
    if kind == "material":
        entry["stack"] = 50
    if entry["slot"] in WEARS and kind != "ammo":
        entry["durability"] = DURABILITY
    return entry


def place_materials(items, old_items):
    """Where each material drops: an old material's stages, or one stage of its element."""
    taken = {new: old_items[old]["drops_in"] for old, new in MATERIALS.items()}
    turn = {el: 0 for el in STAGES}
    for key, entry in items.items():
        if entry["type"] != "material":
            continue
        if key in taken:
            entry["drops_in"] = list(taken[key])
            continue
        stages = STAGES[element_of(entry["name"])]
        el = element_of(entry["name"])
        entry["drops_in"] = [stages[turn[el] % len(stages)]]
        turn[el] += 1


def old_class(key, entry):
    """Bow, crossbow, spear, arrow or bolt, read from an old item's key."""
    for word in ("crossbow", "bow", "spear", "bolt", "arrow"):
        if word in key:
            return word
    return entry["type"]


def stats(entry):
    return entry.get("attack", 0) + entry.get("defense", 0) + entry.get("armor", 0)


def nearest(old_key, old, items, classes):
    """The new item that takes an old one's place: same type (and the same kind
    of bow or ammo), a vocation in common (or none), the closest level and then
    the closest attack, defense and armor."""
    if old_key in MATERIALS:
        return MATERIALS[old_key]
    if old["type"] in ("consumable", "tool", "key"):
        return old_key
    best = None
    for key, entry in items.items():
        if entry["type"] != old["type"]:
            continue
        if old["type"] in ("distance", "ammo") and classes[key] != old_class(old_key, old):
            continue
        if old["vocations"] and entry["vocations"] and not set(old["vocations"]) & set(entry["vocations"]):
            continue
        score = (abs(entry["level"] - old["level"]), abs(stats(entry) - stats(old)), entry["level"] > old["level"])
        if best is None or score < best[0]:
            best = (score, key)
    if best is None:
        raise SystemExit(f"no new item for {old_key}")
    return best[1]


def main():
    rows = json.load(open(SHEET, encoding="utf-8"))["items"]
    if os.path.exists(MAPPING):
        # The list being replaced: the one items.json had before the sheet.
        old_items = json.load(open(MAPPING, encoding="utf-8"))["old_items"]
    else:
        old_items = json.load(open(OLD_ITEMS, encoding="utf-8"))["items"]
    items, classes = {}, {}
    sheet_class = {"BOW": "bow", "CROSSBOW": "crossbow", "SPEAR": "spear", "STAR": "spear",
                   "ARROW": "arrow", "BOLT": "bolt"}
    for row in rows:
        if row["name"] in NOT_ITEMS:
            continue
        key = key_for(row["name"], items)
        entry = convert(row, key)
        entry.update(BALANCED.get(key, {}))
        items[key] = entry
        classes[key] = sheet_class.get(row["slot"], entry["type"])
    # Potions, rope and torch stay as they were.
    for row in old.ITEMS:
        item_id, name, kind, rarity, level, vocs, stats, price, desc = row
        if kind not in ("consumable", "tool"):
            continue
        entry = {"name": name, "type": kind, "slot": "", "rarity": rarity, "level": level,
                 "vocations": [old.VOC[v] for v in vocs], "price": price,
                 "sell": old.sell_price(price), "desc": desc}
        entry.update(stats)
        items[item_id] = entry

    # Keys of the chests are not in the sheet either (migration 037).
    with open(OLD_ITEMS, encoding="utf-8") as fh:
        items.update({k: e for k, e in json.load(fh)["items"].items() if e["type"] == "key"})

    place_materials(items, old_items)
    mapping = {k: nearest(k, e, items, classes) for k, e in old_items.items()}
    with open(MAPPING, "w", encoding="utf-8") as fh:
        json.dump({"note": "Old item key -> the item that takes its place (migration 025).",
                   "map": mapping, "old_items": old_items}, fh, ensure_ascii=False, indent=1)

    stock = {}
    for key, rule in old.MERCHANTS.items():
        ids = []
        for item_id, entry in items.items():
            if item_id in rule.get("without", ()):
                continue
            if entry["type"] not in rule["types"] or entry["level"] > rule["max_level"]:
                continue
            if entry["rarity"] in ("epic", "legendary"):
                continue
            allowed = rule.get("vocations")
            if allowed is not None and entry["vocations"] and not any(v in allowed for v in entry["vocations"]):
                continue
            ids.append(item_id)
        stock[key] = {"name": rule["name"], "items": ids}

    with open(os.path.join(ROOT, "items", "data", "items.json"), "w", encoding="utf-8") as fh:
        json.dump({"items": items, "merchants": stock}, fh, ensure_ascii=False, indent=1)
    kinds = {}
    for entry in items.values():
        kinds[entry["type"]] = kinds.get(entry["type"], 0) + 1
    print(len(items), "items", kinds, {k: len(v["items"]) for k, v in stock.items()})


if __name__ == "__main__":
    main()
