#!/usr/bin/env python3
"""What build_items_from_sheet.py uses besides the item sheet: the potions, the
scroll and the tools, which the sheet doesn't have, what each merchant sells and
the rules for prices, wear and icon folders. This file writes nothing itself.

Row: id, name, type, rarity, level, vocations, stats, price, desc.
  type: consumable tool
  vocations: "" (all) or letters K P S D
  stats: dict with effect, stack
"""
VOC = {"K": "knight", "P": "paladin", "S": "sorcerer", "D": "druid"}
SLOT = {
    "sword": "weapon", "axe": "weapon", "club": "weapon", "distance": "weapon",
    "wand": "weapon", "rod": "weapon", "ammo": "ammo", "shield": "shield",
    "spellbook": "shield", "head": "head", "body": "body", "legs": "legs",
    "boots": "boots", "amulet": "amulet", "ring": "ring", "backpack": "backpack",
    "consumable": "", "tool": "",
}

R = "common"; U = "uncommon"; RA = "rare"; E = "epic"; L = "legendary"

ITEMS = [
    ("potion_health", "Poção de Vida", "consumable", R, 1, "", {"effect": "Recupera 40% da vida contra o chefe da invasão", "stack": 100}, 45, "Líquido vermelho de gosto amargo."),
    ("potion_strong_health", "Poção Forte de Vida", "consumable", U, 1, "", {"effect": "Recupera 80% da vida contra o chefe da invasão", "stack": 100}, 115, "Para quem enfrenta o que não deveria."),
    ("potion_stamina", "Poção de Stamina", "consumable", U, 1, "", {"effect": "+10 de stamina, uma por dia", "stack": 20}, 500, "Tem gosto de sol da manhã e de café requentado."),
    ("scroll_xp", "Pergaminho da Sabedoria", "consumable", RA, 1, "", {"effect": "+25% de experiência na próxima caçada", "stack": 20}, 150, "Palavras antigas que aguçam a mente."),
    ("rope", "Corda", "tool", R, 1, "", {"effect": "Sobe por buracos"}, 50, "Útil para escapar de armadilhas."),
    ("torch", "Tocha", "tool", R, 1, "", {"effect": "Ilumina por 60s", "stack": 20}, 4, "Ilumina áreas escuras."),
]

# Which NPC sells what.  Order is the order shown in the market. The
# potions are sold only by the alchemist ("without").
MERCHANTS = {
    "general": {
        "name": "Mercado",
        "types": ["consumable", "tool", "backpack", "amulet", "ring", "trinket"],
        "max_level": 60,
        "without": ["potion_health", "potion_strong_health", "potion_stamina"],
    },
    "smith": {
        "name": "Ferreiro",
        "types": ["sword", "axe", "club", "distance", "ammo", "shield", "head", "body", "legs", "boots"],
        "max_level": 60,
    },
    "magic": {
        "name": "Loja de Magia",
        "types": ["wand", "rod", "spellbook", "amulet", "ring", "consumable"],
        "max_level": 60,
        "without": ["potion_health", "potion_strong_health", "potion_stamina"],
        "vocations": ["sorcerer", "druid", ""],
    },
    "alchemy": {
        "name": "Laboratório da Alquimista",
        "types": ["consumable", "tool"],
        "max_level": 60,
    },
}


# Durability of a new copy of worn gear. Rings, amulets, ammo,
# backpacks and consumables never wear, so they get none.
WEARS = ("weapon", "shield", "head", "body", "legs", "boots")
DURABILITY = 40


def sell_price(price):
    return max(1, round(price * 0.25))


def icon_folder(kind, slot):
    """The folder in items/: weapons and ammo, materials, what else is worn, and the rest, trinkets too."""
    if kind == "material":
        return "materials"
    if slot in ("weapon", "ammo"):
        return "weapons"
    return "equipment" if slot not in ("", "trinket") else "consumables"
