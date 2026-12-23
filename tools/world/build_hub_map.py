#!/usr/bin/env python3
"""Builds the town from the pictures Fabio had drawn for it.

  stone.png     cobblestones                 grass.png    grass with flowers
  houses_a.png  shop, smithy, bank, tower    houses_b.png alchemist, chapel, hunter, guild
  places.png    portal, fountain, wagon, tent (2 x 2 like the houses)
  objects.png   sixteen things of the square, 4 x 4
  plants.png    trees, bushes and flower beds, 3 x 4

It writes:
  world/town/art/hub_map.png          the ground: grass, paved roads and shadows
  world/town/art/portal_*.png         the portal's arch and the whirl inside it
  world/prefabs/props/town_*.tscn     what stands on the ground, one scene each
  world/town/data/hub_layout.json     props, walls, townspeople, portal and training ground
Every prop's footprint is also in "walls", because the server checks those
(run `npm run sync:town` in tibia-back-end afterwards).
The pictures themselves stay out of the repository.

Usage: python3 tools/world/build_hub_map.py <folder with the seven pictures>
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sprites"))
import build_pack_stages as painted  # noqa: E402
import build_prefabs as prefabs  # noqa: E402
import native_pixels  # noqa: E402
from quilt import quilt  # noqa: E402

TOWN = os.path.join(prefabs.ROOT, "world", "town")
W, H = 1216, 1168
EDGE, SOUTH = 72, 100           # how deep the woods around the town are
STEP, FINE = 4.2, 6             # pixels of the pictures that make one of the game: buildings, objects
GOLD, FIRE = (1.0, 0.78, 0.4), (1.0, 0.6, 0.25)

# name -> (picture, row, column, solid footprint (width, height, lift) or None)
BUILDINGS = {
    "town_shop": ("houses_a", 0, 0, (136, 84, 6)),
    "town_smithy": ("houses_a", 0, 1, (132, 84, 6)),
    "town_bank": ("houses_a", 1, 0, (142, 76, 4)),
    "town_mage_tower": ("houses_a", 1, 1, (96, 70, 8)),
    "town_alchemist": ("houses_b", 0, 0, (134, 84, 6)),
    "town_chapel": ("houses_b", 0, 1, (120, 84, 4)),
    "town_hunter_lodge": ("houses_b", 1, 0, (146, 78, 4)),
    "town_guild_hall": ("houses_b", 1, 1, (132, 84, 4)),
    "town_fountain": ("places", 0, 1, (126, 62, 5)),
    "town_wagon": ("places", 1, 0, (136, 46, 8)),
    "town_tent": ("places", 1, 1, (120, 58, 8)),
}
OBJECTS = {
    "town_lamp": (0, 0, (12, 8, 2)),
    "town_bench": (0, 1, (40, 10, 2)),
    "town_well": (0, 2, (34, 18, 2)),
    "town_fruit_stall": (0, 3, (44, 18, 2)),
    "town_cloth_stall": (1, 0, (44, 18, 2)),
    "town_wheelbarrow": (1, 1, (34, 12, 3)),
    "town_barrels": (1, 2, (34, 12, 2)),
    "town_crates": (1, 3, (42, 16, 2)),
    "town_sacks": (2, 0, (42, 14, 2)),
    "town_target": (2, 2, (30, 10, 2)),
    "town_weapon_rack": (2, 3, (44, 10, 2)),
    "town_fence": (3, 0, (46, 8, 4)),
    "town_palisade": (3, 1, (40, 10, 4)),
    "town_sign": (3, 2, (16, 8, 2)),
    "town_banner": (3, 3, (14, 8, 2)),
}
TREES = {
    "town_oak": (0, 0, (34, 14, 5)),
    "town_round_tree": (0, 1, (16, 10, 3)),
    "town_pine": (0, 2, (16, 10, 3)),
    "town_maple": (0, 3, (18, 10, 3)),
}
PLANTS = {
    "town_bush": (1, 0, (30, 12, 3)),
    "town_berry_bush": (1, 1, (30, 12, 3)),
    "town_hedge": (1, 2, (48, 12, 3)),
    "town_yellow_flowers": (1, 3, (42, 12, 1)),
    "town_blue_flowers": (2, 0, (44, 12, 1)),
    "town_stump": (2, 1, (32, 12, 4)),
    "town_rock": (2, 2, (40, 14, 3)),
    "town_tall_grass": (2, 3, None),
}
DUMMY = (2, 1)                  # the training dummy: drawn by the game, not a prop
# name -> (colour, height of the light as a share of the drawing, flickers)
LIGHTS = {"town_lamp": (GOLD, 0.58, True), "town_tent": (FIRE, 0.12, True), "town_wagon": (FIRE, 0.12, True),
          "town_chapel": (GOLD, 0.45, False), "town_smithy": (FIRE, 0.25, True), "town_guild_hall": (GOLD, 0.3, False),
          "town_shop": (GOLD, 0.3, False)}
SWAY = {"town_banner": 0.03, "town_oak": 0.012, "town_round_tree": 0.018, "town_pine": 0.012, "town_maple": 0.018, "town_tall_grass": 0.06}

PORTAL = (608, 204)
SPAWN = (608, 690)
SQUARE = (608, 556, 156, 116)   # centre and half sizes
# Paved streets, as bent lines, with half their width; the paths of trodden earth too.
STREETS = [([(608, 190), (592, 300), (612, 430)], 32), ([(608, 640), (640, 770), (598, 890), (610, 1080)], 30),
           ([(500, 540), (400, 506), (270, 474), (170, 478)], 24), ([(712, 540), (830, 506), (970, 474), (1066, 492)], 24)]
PATHS = [([(172, 384), (190, 478)], 26), ([(322, 404), (332, 480)], 28), ([(806, 254), (712, 276), (610, 280)], 22),
         ([(820, 446), (838, 506)], 30), ([(972, 408), (976, 474)], 28),
         ([(560, 660), (470, 736), (352, 764), (230, 700), (164, 656)], 24), ([(352, 764), (322, 880), (300, 1000)], 26),
         ([(650, 690), (780, 728), (900, 746), (1000, 722)], 24), ([(890, 746), (850, 830), (852, 920)], 24),
         ([(190, 1010), (420, 978)], 34), ([(322, 890), (470, 900), (600, 880)], 18)]
TRAINING = (724, 912, 256, 104)
DUMMIES = [(788, 974), (852, 984), (916, 974)]
PLACES = [
    ("town_alchemist", 172, 380), ("town_shop", 322, 404), ("town_mage_tower", 806, 250), ("town_smithy", 820, 444),
    ("town_guild_hall", 972, 408), ("town_hunter_lodge", 164, 650), ("town_bank", 352, 742), ("town_chapel", 1000, 716),
    ("town_fountain", 608, 572), ("town_wagon", 214, 1000), ("town_tent", 396, 962),
    # the square
    ("town_bench", 486, 600), ("town_bench", 742, 616), ("town_well", 716, 428), ("town_sign", 566, 712),
    ("town_lamp", 520, 462), ("town_lamp", 700, 652), ("town_lamp", 556, 322), ("town_lamp", 450, 566), ("town_lamp", 682, 806),
    ("town_banner", 508, 206), ("town_banner", 708, 206), ("town_crates", 742, 208), ("town_barrels", 470, 214),
    # the market street
    ("town_fruit_stall", 408, 566), ("town_cloth_stall", 352, 550), ("town_barrels", 414, 404), ("town_crates", 424, 430),
    ("town_sacks", 292, 548), ("town_wheelbarrow", 118, 444), ("town_barrels", 98, 392), ("town_lamp", 252, 446),
    # the smithy and the guild
    ("town_weapon_rack", 744, 466), ("town_crates", 896, 450), ("town_barrels", 1068, 412), ("town_banner", 1050, 430),
    ("town_sacks", 1096, 430), ("town_lamp", 906, 540),
    # behind the bank
    ("town_barrels", 446, 744), ("town_crates", 262, 742), ("town_target", 94, 690), ("town_stump", 262, 640), ("town_lamp", 452, 800),
    # the chapel and its graves
    ("gravestone", 1094, 620), ("gravestone_cross", 1124, 634), ("undead_grave", 1096, 662), ("gravestone_cross", 1088, 704),
    ("gravestone", 1122, 682), ("undead_grave_b", 1118, 724), ("town_fence", 1088, 752), ("town_lamp", 912, 706), ("town_maple", 1104, 584),
    # camps and training ground
    ("town_crates", 314, 1026), ("town_sacks", 484, 978), ("town_barrels", 116, 1016),
    ("town_fence", 750, 914), ("town_fence", 801, 914), ("town_fence", 903, 914), ("town_fence", 954, 914),
    ("town_weapon_rack", 1016, 940), ("town_target", 1016, 990), ("town_banner", 712, 928),
    # the southern gate
    ("town_lamp", 556, 1050), ("town_lamp", 666, 1050),
    # what grew where nobody walks
    ("town_oak", 262, 226), ("town_pine", 122, 214), ("town_pine", 414, 238), ("town_pine", 380, 172), ("town_oak", 966, 236),
    ("town_pine", 1092, 246), ("town_pine", 1052, 180), ("town_oak", 470, 366), ("town_pine", 108, 836), ("town_oak", 206, 846),
    ("town_oak", 1090, 872), ("town_pine", 1112, 1030), ("town_oak", 486, 866), ("town_pine", 754, 846), ("town_oak", 852, 640),
    ("town_rock", 330, 246), ("town_stump", 904, 262), ("town_rock", 690, 352), ("town_bush", 460, 300), ("town_rock", 782, 610),
    ("town_bush", 930, 596), ("town_tall_grass", 520, 380), ("town_tall_grass", 246, 610), ("town_tall_grass", 1010, 860),
    ("town_rock", 984, 836), ("town_tall_grass", 480, 1040), ("town_stump", 742, 1050), ("town_bush", 836, 1052), ("town_tall_grass", 700, 740),
]
WOODS = ["town_oak", "town_oak", "town_pine", "town_pine", "town_pine", "town_maple"]
UNDERGROWTH = ["town_bush", "town_stump", "town_tall_grass", "town_tall_grass", "town_rock"]
# Who stands where, before saying the words of TOWNSPEOPLE.
SPOTS = {"merchant": (356, 424), "smith": (848, 466), "banker": (392, 760), "mage": (838, 268), "quest": (1010, 426),
         "guard": (536, 224), "hunter": (200, 670), "alchemist": (208, 400), "traveler": (254, 1024), "priest": (1034, 734),
         "adventurer": (430, 984)}
TOWNSPEOPLE = [
    {"id": "merchant", "name": "Mercador Bruno", "role": "shop", "merchant": "general",
     "greeting": "Bem-vindo! Poções, cordas, anéis e amuletos. Quer dar uma olhada?"},
    {"id": "smith", "name": "Ferreira Tália", "role": "shop", "merchant": "smith",
     "greeting": "Armas e armaduras feitas aqui mesmo, na forja. Escolha com calma."},
    {"id": "banker", "name": "Banqueira Odete", "role": "bank",
     "greeting": "Ouro guardado aqui rende todo dia. Quer depositar, sacar ou abrir um baú?"},
    {"id": "mage", "name": "Maga Selene", "role": "shop", "merchant": "magic",
     "greeting": "Varinhas, bastões e grimórios para quem usa magia."},
    {"id": "quest", "name": "Mestra Iara", "role": "quests",
     "greeting": "Tenho missões para quem tem coragem. E uma recompensa por dia para quem aparece."},
    {"id": "guard", "name": "Guarda Rui", "role": "talk",
     "greeting": "Diga para onde quer caçar e eu abro o portal. Depois é só entrar nele."},
    {"id": "hunter", "name": "Caçador Davi", "role": "bestiary",
     "greeting": "Já enfrentei cada um desses chefões e voltei para contar. Quer saber com o que está lidando?"},
    {"id": "alchemist", "name": "Alquimista Nádia", "role": "shop", "merchant": "alchemy",
     "greeting": "Poções fortes, antídotos e pergaminhos. Não saia para o pântano sem antídoto."},
    {"id": "traveler", "name": "Viajante Caio", "role": "lore",
     "greeting": "Andei por todas as terras que o portal alcança. Sente aqui que eu conto.",
     "lines": [
         "Na Floresta Sombria, a árvore mais velha acordou. Chamam de Matriarca dos Espinhos. Fique longe quando as raízes racharem o chão.",
         "Nas Ruínas Antigas flutua o Olho Coroado. Ele pulsa magia em volta de si; ataque e se afaste.",
         "O Colosso Glacial não sente frio. Use fogo, energia ou aço contra ele.",
         "Na Cripta Esquecida, o Rei Ossário ignora magia da morte. Só vá depois do nível 20.",
         "No Pântano Venenoso vive a Hidra do Lodo. Ela cura as próprias cabeças, então não pare de bater. Nível 35, no mínimo.",
     ]},
    {"id": "priest", "name": "Sacerdotisa Lúcia", "role": "lore",
     "greeting": "A luz acompanha quem volta para casa. Que conselho você quer ouvir?",
     "lines": [
         "Guarde ouro no banco antes de caçar. O que fica na bolsa pode se perder.",
         "Cada chefão muda de comportamento quando perde vida. Na última fase ele bate bem mais forte.",
         "Leve poções da Alquimista Nádia. Uma poção na hora certa vale mais que uma espada nova.",
         "Caçar junto de outros jogadores é mais seguro. Converse com eles pelo chat da cidade.",
     ]},
    {"id": "adventurer", "name": "Aventureiro Téo", "role": "lore",
     "greeting": "Chegou agora? Eu também comecei com uma espada velha e muita vontade. Posso dar umas dicas.",
     "lines": [
         "Na caçada você começa só com a arma. As magias aparecem para escolher conforme você sobe de nível lá dentro.",
         "Quando o tempo da fase acaba, o chefão aparece. Só sai de lá com a vitória quem derruba ele.",
         "Equipamento gasta com o uso. Antes que a peça chegue a zero, leve para a Ferreira Tália consertar.",
         "Item que não serve pode virar pó, e o pó melhora na forja o que você usa. Bloqueie as peças de que gosta para não perder.",
         "Quer mudar de aparência? O Viajante Caio vende trajes. Alguns são só da sua vocação.",
     ]},
]


def ways(f, lines):
    """Below 0 on any of these bent ways."""
    return np.minimum.reduce([stretch(f, start, end, half) for points, half in lines for start, end in zip(points, points[1:])])


def stretch(f, start, end, half):
    (x0, y0), (x1, y1) = start, end
    long = max((x1 - x0) ** 2 + (y1 - y0) ** 2, 1)
    at = np.clip(((f.xs - x0) * (x1 - x0) + (f.ys - y0) * (y1 - y0)) / long, 0, 1)
    return np.hypot(f.xs - x0 - at * (x1 - x0), f.ys - y0 - at * (y1 - y0)) - half


def aged(art, fire=True):
    """The pictures came in toy colours. This town is old and seldom sees the sun:
    duller and darker, and only what burns keeps its colour."""
    px = np.array(art.convert("RGBA")).astype(float)
    rgb = px[..., :3]
    grey = (rgb @ (0.3, 0.59, 0.11))[..., None]
    burns = (rgb[..., 0] > 225) & (rgb[..., 1] > 110) & (rgb[..., 2] < 110)
    dull = ((grey + (rgb - grey) * 0.52) / 255) ** 1.18 * 255 * (0.86, 0.84, 0.86)
    px[..., :3] = np.where(burns[..., None] & fire, rgb, dull).clip(0, 255)
    return Image.fromarray(px.astype(np.uint8))


def meadow(texture):
    """Grass that nobody waters; its flowers are gone."""
    px = np.array(texture).astype(float)
    grey = px.mean(axis=2, keepdims=True)
    green = (px[..., 1] > px[..., 0]) & (px[..., 0] < 170)
    middle = px[green].mean(axis=0)
    calm = np.where(green[..., None], middle + (px - middle) * 0.6, middle)
    grey = calm.mean(axis=2, keepdims=True)
    return ((grey + (calm - grey) * 0.42) * (0.84, 0.74, 0.8)).clip(0, 255).astype(np.uint8)


def earth(f):
    """Trodden earth, in four browns."""
    tone = f.noise(40, 4) + f.np.normal(0, 0.16, (H, W))
    browns = np.array([(74, 62, 50), (82, 69, 55), (90, 76, 60), (99, 84, 67)], np.uint8)
    return browns[np.clip((tone * 2.2 + 2).astype(int), 0, 3)]


def ground(folder):
    f = painted.Floor(77, W, H)

    def texture(name, step):
        rgb = np.array(Image.open(os.path.join(folder, name + ".png")).convert("RGB"))
        art = native_pixels.shrunk(rgb, step).convert("RGB")
        return art.crop((2, 2, art.width - 2, art.height - 2))
    rough = f.noise(34, 3) * 13
    cx, cy, rx, ry = SQUARE
    square = np.hypot((f.xs - cx) / rx, (f.ys - cy) / ry) * ry - ry
    paved = np.minimum(square, ways(f, STREETS)) + rough * 1.3
    x, y, wide, high = TRAINING
    yard = np.hypot(np.maximum(np.abs(f.xs - x - wide / 2) - wide / 2 + 14, 0), np.maximum(np.abs(f.ys - y - high / 2) - high / 2 + 14, 0)) - 14
    # Stones sank here and there, and people walk beside the street as well.
    worn = f.noise(26, 2)
    stone = (paved < 0) & ~((worn > 0.62) & (paved > -26))
    dirt = (np.minimum(np.minimum(paved - 26, yard), ways(f, PATHS) + rough) + f.noise(18, 2) * 9 < 0) & ~stone
    f.px[:] = quilt(meadow(texture("grass", 5)), f.rng, W, H)
    f.lay(dirt, earth(f), (52, 50, 34))
    f.lay(stone, quilt(np.array(aged(texture("stone", 5)).convert("RGB")), f.rng, W, H), (44, 40, 34))
    near = painted.grow(stone, 3) & ~stone            # the grass is lower beside the stones
    f.px[near] = f.px[near] * 0.8
    return f


def shadow(f, x, y, wide, high):
    """What stands here darkens the ground at its foot."""
    far = np.hypot((f.xs - x - wide * 0.04) / (wide * 0.56), (f.ys - y + high * 0.3) / high)
    f.px[:] = (f.px * np.where(far < 0.86, 0.66, np.where(far < 1, 0.82, 1.0))[..., None]).astype(np.uint8)


def portal_art(gate):
    """The arch with nothing inside, and the whirl of its opening as a grey disc
    the game turns and colours. Returns where the opening is."""
    px = np.array(gate)
    r, g, b = (px[..., i].astype(int) for i in range(3))
    blue = (b > r + 50) & (b > 90) & (px[..., 3] > 0)
    ys, xs = np.mgrid[0:px.shape[0], 0:px.shape[1]]
    inside = np.zeros(blue.shape, bool)
    for part in painted.parts(blue, 0):
        if part.sum() > inside.sum():
            inside = part
    left, right, top, bottom = xs[inside].min(), xs[inside].max(), ys[inside].min(), ys[inside].max()
    # Its darkest arms are nearly black: everything between its two sides is opening.
    for row in range(top, bottom + 1):
        line = np.flatnonzero(inside[row])
        inside[row, line.min():line.max() + 1] = True
    cx, cy = (left + right) / 2, (top + bottom) / 2 + 2
    size = 2 * math.ceil(math.hypot(right - left, bottom - top) / 2) + 6
    half = size / 2
    yy, xx = np.mgrid[0:size, 0:size] + 0.5 - half
    turn, far = np.arctan2(yy, xx), np.hypot(xx, yy)
    # Past the sides of the opening the disc repeats what is closer to its centre.
    reach = (right - left) / 2 - 1
    close = np.where(far > reach, 2 * reach - far, far).clip(0)
    light = np.array(gate)[..., 1]      # its green goes from the dark arms to the bright ones
    whirl = light[(cy + np.sin(turn) * close).round().astype(int), (cx + np.cos(turn) * close).round().astype(int)]
    disc = np.dstack([whirl] * 3 + [np.where(far < half, 255, 0)]).astype(np.uint8)
    px[inside] = 0
    Image.fromarray(px).save(os.path.join(TOWN, "art", "portal_arch.png"), optimize=True)
    Image.fromarray(disc).save(os.path.join(TOWN, "art", "portal_whirl.png"), optimize=True)
    opening = {"arch": [round(-cx), -px.shape[0]], "center": [0, round(cy - px.shape[0])]}
    return opening, [round(-cx) + 8, -36, px.shape[1] - 14, 32]


def make_props(folder):
    """Writes the prop scenes. Returns the catalog and the portal's drawing."""
    path = os.path.join(prefabs.OUT, "catalog.json")
    with open(path, encoding="utf-8") as fh:
        catalog = json.load(fh)
    prefabs.LIGHTS.update(LIGHTS)
    prefabs.SWAY.update(SWAY)
    pictures = {name: native_pixels.figures(os.path.join(folder, name + ".png"), 2, 2, STEP) for name in ("houses_a", "houses_b", "places")}
    objects = native_pixels.figures(os.path.join(folder, "objects.png"), 4, 4, FINE, "fine")
    trees = native_pixels.figures(os.path.join(folder, "plants.png"), 3, 4, STEP)
    plants = native_pixels.figures(os.path.join(folder, "plants.png"), 3, 4, FINE, "fine")
    drawn = [(name, pictures[picture][row][column], foot) for name, (picture, row, column, foot) in BUILDINGS.items()]
    drawn += [(name, objects[row][column], foot) for name, (row, column, foot) in OBJECTS.items()]
    drawn += [(name, trees[row][column], foot) for name, (row, column, foot) in TREES.items()]
    drawn += [(name, plants[row][column], foot) for name, (row, column, foot) in PLANTS.items()]
    for name, art, foot in drawn:
        art = aged(art, name not in TREES)
        art.save(os.path.join(prefabs.ART, name + ".png"), optimize=True)
        catalog[name] = {**prefabs.write_scene(name, art.width, art.height, foot), "source": "Fabio"}
    aged(objects[DUMMY[0]][DUMMY[1]]).save(os.path.join(TOWN, "art", "training_dummy.png"), optimize=True)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, indent=1, sort_keys=True)
    return catalog, aged(pictures["places"][0][0])


def woods(f):
    """The trees around the town: the ones nobody walks behind become part of
    the ground, and the southern ones are returned to stand in front of people."""
    rng, behind, front = f.rng, [], []
    for x in range(10, W, 46):
        behind += [(x + rng.randint(-8, 8) + shift, y + rng.randint(-6, 6)) for y, shift in ((40, 0), (66, 23))]
        front += [(x + rng.randint(-8, 8) + shift, y + rng.randint(-6, 6)) for y, shift in ((H - 6, 0), (H + 26, 23))]
    for y in range(100, H - 20, 44):
        behind += [(x + rng.randint(-5, 5), y + rng.randint(-8, 8) + shift) for x, shift in ((4, 0), (36, 22), (W - 36, 22), (W - 4, 0))]
    painting = Image.fromarray(f.px).convert("RGBA")
    for x, y in sorted(behind, key=lambda at: at[1]):
        art = Image.open(os.path.join(prefabs.ART, rng.choice(WOODS) + ".png")).convert("RGBA")
        painting.paste(art, (x - art.width // 2, y - art.height), art)
    f.px[:] = np.array(painting.convert("RGB"))
    found = [(rng.choice(WOODS), x, y) for x, y in front]
    for _ in range(16):
        side = rng.choice((90, W - 90))
        found.append((rng.choice(UNDERGROWTH), side + rng.randint(-8, 8), rng.randint(150, H - 130)))
    return found


def main():
    folder = sys.argv[1]
    catalog, gate = make_props(folder)
    opening, gate_foot = portal_art(gate)
    f = ground(folder)
    props = PLACES + woods(f)
    walls = [[0, 0, W, EDGE], [0, H - SOUTH, W, SOUTH], [0, 0, EDGE, H], [W - EDGE, 0, EDGE, H],
             [PORTAL[0] + gate_foot[0], PORTAL[1] + gate_foot[1], *gate_foot[2:]]]
    shadow(f, PORTAL[0] + gate_foot[0] + gate_foot[2] / 2, PORTAL[1], gate_foot[2], 20)
    for name, x, y in props:
        foot = catalog[name]["solid"]
        if foot:
            shadow(f, x, y, foot[0], max(8, min(foot[1] * 0.4, 20)))
            if y < H - SOUTH:
                walls.append([x - foot[0] // 2, y - foot[2] - foot[1], foot[0], foot[1]])
    Image.fromarray(f.px).quantize(220, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(
        os.path.join(TOWN, "art", "hub_map.png"), optimize=True)
    layout = {
        "size": [W, H], "spawn": list(SPAWN), "portal": list(PORTAL), "portal_art": opening,
        "props": [{"name": name, "x": x, "y": y} for name, x, y in props],
        "walls": walls,
        "npcs": [{"id": who["id"], "name": who["name"], "pos": list(SPOTS[who["id"]]), **who} for who in TOWNSPEOPLE],
        "training": {"area": list(TRAINING), "dummies": [list(spot) for spot in DUMMIES]},
    }
    with open(os.path.join(TOWN, "data", "hub_layout.json"), "w", encoding="utf-8") as fh:
        json.dump(layout, fh, ensure_ascii=False, indent=1)
    print("town", (W, H), "props", len(props), "walls", len(walls))


if __name__ == "__main__":
    main()
