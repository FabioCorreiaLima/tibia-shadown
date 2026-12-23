#!/usr/bin/env python3
"""Builds the hub town (assets/world/hub_map.png) from the project's own
dungeon tileset (assets/tilemap/Tilemap/tilemap_packed.png), plus
data/world/hub_layout.json (walls, NPC spots, portal, spawn).

The tileset has no grass or trees, so those are drawn here in the same
palette and outline.  The map is laid out on a 16px grid and saved at 2x,
so one tile is 32px in game and matches the 64px character frames.

Run:  python3 tools/world/build_hub_map.py
NPC and character sprites come from tools/sprites/build_character_frames.py.
"""
import colorsys
import json
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
TILESET = os.path.join(ROOT, "world", "tiles", "tilemap", "Tilemap", "tilemap_packed.png")
T = 16                      # tile size on the source grid
S = 2                       # saved scale
W, H = 48, 40               # map size in tiles
rng = random.Random(7)

sheet = Image.open(TILESET).convert("RGBA")
COLS = sheet.width // T


def tile(index):
    x, y = (index % COLS) * T, (index // COLS) * T
    return sheet.crop((x, y, x + T, y + T))


def c(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def tinted(index, hue, sat=0.55):
    """Recolour the light stone of a tile to a roof colour, keep outlines."""
    im = tile(index)
    px = im.load()
    for y in range(T):
        for x in range(T):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.18 < v and (200 / 360 < h < 240 / 360) and s < 0.5:
                rr, gg, bb = colorsys.hsv_to_rgb(hue / 360, sat, min(1.0, v * 0.95))
                px[x, y] = (round(rr * 255), round(gg * 255), round(bb * 255), a)
    return im


OUT = c("#262B44")
DARK = c("#3F2631")
GRASS = [c("#5A8C3C"), c("#5E903E"), c("#57893A"), c("#5C8E3D")]
GRASS_HI = c("#76A84A")
GRASS_LO = c("#467030")

img = Image.new("RGBA", (W * T, H * T), GRASS[0])
d = ImageDraw.Draw(img)
walls = []          # rects in source pixels [x, y, w, h]


def put(index, tx, ty, im=None):
    t = im if im is not None else tile(index)
    img.alpha_composite(t, (tx * T, ty * T))


def wall(tx, ty, tw, th):
    walls.append([tx * T, ty * T, tw * T, th * T])


# ---------------------------------------------------------------- grass
for ty in range(H):
    for tx in range(W):
        x, y = tx * T, ty * T
        d.rectangle([x, y, x + T - 1, y + T - 1], fill=rng.choice(GRASS))
        for _ in range(2):
            px, py = x + rng.randrange(1, T - 2), y + rng.randrange(3, T)
            d.point((px, py), fill=GRASS_HI)
            d.point((px + 1, py - 1), fill=GRASS_HI)
            d.point((px, py + 1), fill=GRASS_LO)

cx, cy = 24, 21     # plaza centre in tiles
SAND = [48, 48, 48, 49, 50, 51]


def sand(tx, ty):
    put(rng.choice(SAND), tx, ty)


# roads, then the paved plaza over them
for ty in range(3, H - 2):
    for tx in range(cx - 1, cx + 2):
        sand(tx, ty)
for tx in range(2, W - 2):
    for ty in range(cy - 1, cy + 2):
        sand(tx, ty)
for tx, ty in [(12, 15), (12, 16), (12, 17), (36, 15), (36, 16), (36, 17),
               (12, 25), (12, 26), (12, 27), (36, 25), (36, 26), (36, 27)]:
    for k in (-1, 0, 1):
        sand(tx + k, ty)
for ty in range(H):
    for tx in range(W):
        dist = (tx - cx) ** 2 + (ty - cy) ** 2
        if dist <= 6.5 ** 2:
            put(42 if rng.random() < 0.7 else 48, tx, ty)

# fountain in the middle of the plaza: spout over a basin of water
put(20, cx, cy - 1)
put(32, cx, cy)
put(31, cx - 1, cy)
put(31, cx + 1, cy)
wall(cx - 1, cy - 1, 3, 2)


# ---------------------------------------------------------------- buildings
ROOF_HUES = {"red": 4, "green": 110, "blue": 215, "purple": 275}


def house(tx, ty, tw, th, roof, sign):
    hue = ROOF_HUES[roof]
    # roof: two rows of the stone ledge, tinted
    for row in range(2):
        for k in range(tw):
            idx = 36 if k == 0 else 39 if k == tw - 1 else (37 if k % 2 else 38)
            put(idx, tx + k, ty + row, tinted(idx, hue, 0.5 if row == 0 else 0.42))
    # walls with windows
    for row in range(2, th):
        for k in range(tw):
            idx = 40
            if row == 3 and k in (1, tw - 2):
                idx = 28
            put(idx, tx + k, ty + row)
    door_x = tx + tw // 2
    put(45, door_x, ty + th - 1)
    put(29, door_x - 2, ty + th - 2)
    put(29, door_x + 2, ty + th - 2)
    put(sign, door_x, ty + th - 2)
    wall(tx, ty, tw, th)


house(8, 8, 9, 7, "red", 115)      # Mercado: red potion sign
house(31, 8, 9, 7, "green", 104)   # Ferreiro: sword sign
house(8, 28, 9, 7, "blue", 89)     # Banco: chest sign
house(31, 28, 9, 7, "purple", 126) # Loja de magia: blue potion sign


def prop(index, tx, ty, solid=True):
    put(index, tx, ty)
    if solid:
        walls.append([tx * T + 2, ty * T + 6, T - 4, T - 6])


# market stalls and storage
prop(63, 17, 12); prop(75, 17, 13); prop(66, 18, 13); prop(66, 7, 13)
# smithy: anvil, weapon rack and a crate of ore
prop(74, 41, 13); prop(103, 42, 12, False); prop(105, 43, 12, False); prop(75, 42, 13)
prop(117, 30, 13, False)
# bank: chests by the door
prop(90, 17, 33); prop(91, 7, 33)
# magic shop: table with potions
prop(72, 41, 33); put(113, 41, 33); prop(72, 42, 33); put(116, 42, 33)
prop(63, 30, 33)
# mission corner west of the plaza: a table, a stool and barrels
prop(72, 16, 20); prop(73, 16, 22, False); prop(66, 15, 19); prop(66, 15, 23)
# barrels and crates along the roads
for tx, ty in [(21, 30), (27, 12), (20, 12), (28, 30)]:
    prop(rng.choice([66, 63, 75]), tx, ty)


# ---------------------------------------------------------------- trees (no trees in the tileset)
def tree(px, py, big=False):
    r = 9 if big else 7
    d.ellipse([px - r + 1, py - 1, px + r - 1, py + 3], fill=(38, 43, 68, 90))
    d.rectangle([px - 2, py - 6, px + 1, py + 1], fill=c("#763B36"), outline=DARK)
    d.ellipse([px - r, py - r * 2 - 2, px + r, py - 3], fill=c("#2E5E2A"), outline=OUT)
    d.ellipse([px - r + 2, py - r * 2, px + r - 3, py - 6], fill=c("#3E7A34"))
    d.ellipse([px - r + 3, py - r * 2 + 1, px - 1, py - r - 1], fill=c("#5AA048"))


for tx in range(0, W):
    for ty in (0, 1, H - 2, H - 1):
        tree(tx * T + 8 + rng.randint(-2, 2), ty * T + 14, rng.random() < .3)
for ty in range(2, H - 2):
    for tx in (0, 1, W - 2, W - 1):
        tree(tx * T + 8 + rng.randint(-2, 2), ty * T + 14, rng.random() < .3)
wall(0, 0, W, 2); wall(0, H - 2, W, 2); wall(0, 0, 2, H); wall(W - 2, 0, 2, H)
for px, py in [(5 * T, 20 * T), (6 * T, 24 * T), (42 * T, 19 * T), (43 * T, 24 * T), (20 * T, 35 * T), (28 * T, 35 * T)]:
    tree(px, py, True)
    walls.append([px - 6, py - 6, 12, 8])
for _ in range(80):
    tx, ty = rng.randrange(3, W - 3), rng.randrange(3, H - 3)
    px, py = tx * T + rng.randrange(2, T - 2), ty * T + rng.randrange(2, T - 2)
    if img.getpixel((px, py))[:3] in [g[:3] for g in GRASS]:
        col = rng.choice([c("#F7C282"), c("#FF706D"), c("#FFFFFF"), c("#C0CBDC")])
        d.point((px, py), fill=col); d.point((px + 1, py), fill=col)
        d.point((px, py + 1), fill=GRASS_LO)

# iron fence along the north road with a gap for the portal path
for tx in range(3, W - 3):
    if cx - 3 <= tx <= cx + 3:
        continue
    put(77, tx, 5)
wall(3, 5, cx - 3 - 3, 1); wall(cx + 4, 5, W - 3 - (cx + 4), 1)

# ---------------------------------------------------------------- portal dais (stone frame from the tileset)
for row, (left, right) in enumerate([(2, 3), (14, 15), (26, 27)]):
    put(left, cx - 1, 2 + row)
    put(right, cx, 2 + row)
    put(0, cx + 1, 2 + row, tile(left).transpose(Image.FLIP_LEFT_RIGHT))
put(7, cx - 2, 2); put(7, cx + 2, 2)
put(19, cx - 2, 3); put(19, cx + 2, 3)
wall(cx - 2, 2, 1, 2); wall(cx + 2, 2, 1, 2)
px, py = cx * T + T // 2, 3 * T + T // 2

big = img.resize((W * T * S, H * T * S), Image.NEAREST)
big.save(os.path.join(ROOT, "world", "town", "art", "hub_map.png"))

# ---------------------------------------------------------------- layout (in saved pixels)
def at(x, y):
    return [x * S, y * S]


layout = {
    "tile": T * S,
    "size": [W * T * S, H * T * S],
    "spawn": at(cx * T + 8, 28 * T),
    "walls": [[v * S for v in r] for r in walls],
    "portal": at(px, py),
    "npcs": [
        {"id": "merchant", "name": "Mercador Bruno", "pos": at(12 * T + 8, 16 * T + 8), "role": "shop", "merchant": "general",
         "greeting": "Bem-vindo! Poções, cordas, anéis e amuletos. Quer dar uma olhada?"},
        {"id": "smith", "name": "Ferreira Tália", "pos": at(36 * T + 8, 16 * T + 8), "role": "shop", "merchant": "smith",
         "greeting": "Armas e armaduras feitas aqui mesmo, na forja. Escolha com calma."},
        {"id": "banker", "name": "Banqueira Odete", "pos": at(12 * T + 8, 26 * T + 12), "role": "bank",
         "greeting": "Ouro guardado aqui rende todo dia. Quer depositar, sacar ou abrir um baú?"},
        {"id": "mage", "name": "Maga Selene", "pos": at(36 * T + 8, 26 * T + 12), "role": "shop", "merchant": "magic",
         "greeting": "Varinhas, bastões e grimórios para quem usa magia."},
        {"id": "quest", "name": "Mestra Iara", "pos": at(17 * T + 12, 21 * T + 8), "role": "quests",
         "greeting": "Tenho missões para quem tem coragem. E uma recompensa por dia para quem aparece."},
        {"id": "guard", "name": "Guarda Rui", "pos": at(cx * T - 34, 7 * T), "role": "talk",
         "greeting": "O portal leva às terras de caça. Novas regiões abrem conforme você fica mais forte."},
        {"id": "hunter", "name": "Caçador Davi", "pos": at(500, 345), "role": "bestiary",
         "greeting": "Já enfrentei cada um desses chefões e voltei para contar. Quer saber com o que está lidando?"},
        {"id": "alchemist", "name": "Alquimista Nádia", "pos": at(700, 345), "role": "shop", "merchant": "alchemy",
         "greeting": "Poções fortes, antídotos e pergaminhos. Não saia para o pântano sem antídoto."},
        {"id": "traveler", "name": "Viajante Caio", "pos": at(80, 345), "role": "lore",
         "greeting": "Andei por todas as terras que o portal alcança. Sente aqui que eu conto.",
         "lines": [
             "Na Floresta Sombria, a árvore mais velha acordou. Chamam de Matriarca dos Espinhos. Fique longe quando as raízes racharem o chão.",
             "Nas Ruínas Antigas flutua o Olho Coroado. Ele pulsa magia em volta de si; ataque e se afaste.",
             "O Colosso Glacial não sente frio. Use fogo, energia ou aço contra ele.",
             "Na Cripta Esquecida, o Rei Ossário ignora magia da morte. Só vá depois do nível 20.",
             "No Pântano Venenoso vive a Hidra do Lodo. Ela cura as próprias cabeças, então não pare de bater. Nível 35, no mínimo.",
         ]},
        {"id": "priest", "name": "Sacerdotisa Lúcia", "pos": at(360, 545), "role": "lore",
         "greeting": "A luz acompanha quem volta para casa. Que conselho você quer ouvir?",
         "lines": [
             "Guarde ouro no banco antes de caçar. O que fica na bolsa pode se perder.",
             "Cada chefão muda de comportamento quando perde vida. Na última fase ele bate bem mais forte.",
             "Leve poções da Alquimista Nádia. Uma poção na hora certa vale mais que uma espada nova.",
             "Caçar junto de outros jogadores é mais seguro. Converse com eles pelo chat da cidade.",
         ]},
        {"id": "adventurer", "name": "Aventureiro Téo", "pos": at(434, 432), "role": "lore",
         "greeting": "Chegou agora? Eu também comecei com uma espada velha e muita vontade. Posso dar umas dicas.",
         "lines": [
             "Na caçada você começa só com a arma. As magias aparecem para escolher conforme você sobe de nível lá dentro.",
             "Quando o tempo da fase acaba, o chefão aparece. Só sai de lá com a vitória quem derruba ele.",
             "Equipamento gasta com o uso. Antes que a peça chegue a zero, leve para a Ferreira Tália consertar.",
             "Item que não serve pode virar pó, e o pó melhora na forja o que você usa. Bloqueie as peças de que gosta para não perder.",
             "Quer mudar de aparência? O Viajante Caio vende trajes. Alguns são só da sua vocação.",
         ]},
    ],
    "training": {"area": [*at(644, 388), *at(88, 52)], "dummies": [at(658, 420), at(688, 426), at(718, 420)]},
}
with open(os.path.join(ROOT, "world", "town", "data", "hub_layout.json"), "w", encoding="utf-8") as fh:
    json.dump(layout, fh, ensure_ascii=False, indent=1)
print("map", big.size, "walls", len(walls))
