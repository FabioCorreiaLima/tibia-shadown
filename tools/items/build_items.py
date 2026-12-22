#!/usr/bin/env python3
"""What build_items_from_sheet.py uses besides the item sheet: the potions, the
scroll and the tools, which the sheet doesn't have, what each merchant sells and
the rules for prices, wear and icon folders. This file writes nothing itself.

Row: id, name, type, rarity, level, vocations, stats, price, icon recipe, desc.
  type: consumable tool
  vocations: "" (all) or letters K P S D
  stats: dict with effect, stack
"""
import os
import sys

HERE = os.path.dirname(__file__)
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "ui_art"))
import generate_item_icons as art  # noqa: E402

P = art.PALETTES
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
    ("potion_health", "Poção de Vida", "consumable", R, 1, "", {"effect": "Recupera 150 de vida", "stack": 100}, 45, lambda: art.potion(P["red"]), "Líquido vermelho de gosto amargo."),
    ("potion_mana", "Poção de Mana", "consumable", R, 1, "", {"effect": "Recupera 80 de mana", "stack": 100}, 50, lambda: art.potion(P["blue"]), "Brilha em azul mesmo no escuro."),
    ("potion_strong_health", "Poção Forte de Vida", "consumable", U, 50, "KP", {"effect": "Recupera 400 de vida", "stack": 100}, 115, lambda: art.potion(P["orange"]), "Para quem enfrenta o que não deveria."),
    ("potion_strong_mana", "Poção Forte de Mana", "consumable", U, 50, "SD", {"effect": "Recupera 200 de mana", "stack": 100}, 95, lambda: art.potion(P["purple"]), "Concentrada e muito forte."),
    ("potion_antidote", "Antídoto", "consumable", R, 1, "", {"effect": "Cura envenenamento", "stack": 100}, 30, lambda: art.potion(P["green"]), "Feito com ervas do pântano."),
    ("scroll_xp", "Pergaminho da Sabedoria", "consumable", RA, 1, "", {"effect": "+25% de experiência na próxima caçada", "stack": 20}, 150, lambda: art.scroll(), "Palavras antigas que aguçam a mente."),
    ("rope", "Corda", "tool", R, 1, "", {"effect": "Sobe por buracos"}, 50, lambda: art.rope(), "Útil para escapar de armadilhas."),
    ("torch", "Tocha", "tool", R, 1, "", {"effect": "Ilumina por 60s", "stack": 20}, 4, lambda: art.torch(), "Ilumina áreas escuras."),
]

# Which NPC sells what.  Order is the order shown in the market. The strong
# potions are sold only by the alchemist ("without").
MERCHANTS = {
    "general": {
        "name": "Mercado",
        "types": ["consumable", "tool", "backpack", "amulet", "ring", "trinket"],
        "max_level": 60,
        "without": ["potion_strong_health", "potion_strong_mana"],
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
        "without": ["potion_strong_health", "potion_strong_mana"],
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


def icon_folder(slot):
    """Weapons and ammo go to items/weapons, other worn things to items/equipment."""
    if slot in ("weapon", "ammo"):
        return "weapons"
    return "equipment" if slot else "consumables"
