#!/usr/bin/env python3
"""Draws the hub town (assets/world/hub_map.png), its NPC and portal sprites,
and writes data/world/hub_layout.json with walls, NPC spots and the portal.

All art is original and drawn here.  Run:  python3 tools/world/build_hub_map.py
"""
import json
import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
T = 16                      # tile size in pixels
W, H = 48, 40               # map size in tiles
rng = random.Random(7)


def c(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


GRASS = [c("#527C36"), c("#557F38"), c("#58823A"), c("#507A34")]
STONE = [c("#8C857A"), c("#99928A"), c("#7E776E"), c("#A39C92")]
PATH = [c("#9C7E56"), c("#A88A60"), c("#8E714C")]
WATER = c("#3E7FB0")
OUT = c("#1A140E")

img = Image.new("RGBA", (W * T, H * T), GRASS[0])
d = ImageDraw.Draw(img)

walls = []      # rects in pixels [x, y, w, h]


def wall(tx, ty, tw, th):
    walls.append([tx * T, ty * T, tw * T, th * T])


# ---------------------------------------------------------------- ground
for ty in range(H):
    for tx in range(W):
        x, y = tx * T, ty * T
        d.rectangle([x, y, x + T - 1, y + T - 1], fill=rng.choice(GRASS))
        for _ in range(3):
            px, py = x + rng.randrange(T), y + rng.randrange(T)
            d.line([(px, py), (px, py - 2)], fill=c("#6E9A48"))

cx, cy = 24, 21     # plaza centre in tiles


def stone_tile(tx, ty):
    x, y = tx * T, ty * T
    d.rectangle([x, y, x + T - 1, y + T - 1], fill=rng.choice(STONE))
    d.line([(x, y + T - 1), (x + T - 1, y + T - 1)], fill=c("#6C665E"))
    d.line([(x + T - 1, y), (x + T - 1, y + T - 1)], fill=c("#6C665E"))
    d.point((x + 2, y + 2), fill=c("#B8B0A6"))


def path_tile(tx, ty):
    x, y = tx * T, ty * T
    d.rectangle([x, y, x + T - 1, y + T - 1], fill=rng.choice(PATH))
    for _ in range(4):
        d.point((x + rng.randrange(T), y + rng.randrange(T)), fill=c("#7A6240"))


# paths first, plaza over them
for ty in range(3, H - 2):
    for tx in range(cx - 1, cx + 2):
        path_tile(tx, ty)
for tx in range(2, W - 2):
    for ty in range(cy - 1, cy + 2):
        path_tile(tx, ty)
for tx, ty in [(12, 15), (12, 16), (12, 17), (36, 15), (36, 16), (36, 17), (12, 25), (12, 26), (12, 27), (36, 25), (36, 26), (36, 27)]:
    for k in (-1, 0, 1):
        path_tile(tx + k, ty)
for ty in range(H):
    for tx in range(W):
        if (tx - cx) ** 2 + (ty - cy) ** 2 <= 7.5 ** 2:
            stone_tile(tx, ty)

# fountain
fx, fy = cx * T + T // 2, cy * T + T // 2
d.ellipse([fx - 34, fy - 30, fx + 34, fy + 30], fill=c("#6C665E"), outline=OUT)
d.ellipse([fx - 28, fy - 24, fx + 28, fy + 24], fill=WATER)
d.ellipse([fx - 22, fy - 18, fx + 10, fy + 6], fill=c("#5A9CCB"))
d.ellipse([fx - 8, fy - 14, fx + 8, fy + 2], fill=c("#B3ACA2"), outline=OUT)
d.rectangle([fx - 3, fy - 26, fx + 3, fy - 6], fill=c("#CFC8BE"), outline=OUT)
for a in range(0, 360, 45):
    px = fx + int(math.cos(math.radians(a)) * 14)
    py = fy - 22 + int(math.sin(math.radians(a)) * 6)
    d.point((px, py), fill=c("#DDF2FF"))
walls.append([fx - 30, fy - 24, 60, 46])


# ---------------------------------------------------------------- buildings
def house(tx, ty, tw, th, roof, sign, door_bottom=True):
    x0, y0 = tx * T, ty * T
    x1, y1 = (tx + tw) * T - 1, (ty + th) * T - 1
    roof_h = th * T // 2
    # walls
    d.rectangle([x0, y0 + roof_h - 6, x1, y1], fill=c("#C9B48E"), outline=OUT)
    for yy in range(y0 + roof_h, y1, 6):
        d.line([(x0 + 1, yy), (x1 - 1, yy)], fill=c("#B39C76"))
    for xx in range(x0, x1, 16):
        d.line([(xx, y0 + roof_h - 5), (xx, y1 - 1)], fill=c("#8E6A44"))
    # roof
    d.polygon([(x0 - 6, y0 + roof_h), (x0 + 10, y0), (x1 - 10, y0), (x1 + 6, y0 + roof_h)], fill=roof[1], outline=OUT)
    for i, yy in enumerate(range(y0 + 4, y0 + roof_h, 5)):
        t = (yy - y0) / roof_h
        lx = x0 + 10 - int(16 * t)
        rx = x1 - 10 + int(16 * t)
        d.line([(lx, yy), (rx, yy)], fill=roof[2 if i % 2 else 0])
    d.line([(x0 + 10, y0 + 1), (x1 - 10, y0 + 1)], fill=roof[0])
    # chimney
    d.rectangle([x1 - 28, y0 - 8, x1 - 20, y0 + 6], fill=c("#7E776E"), outline=OUT)
    # door and windows
    door_x = (x0 + x1) // 2
    if door_bottom:
        d.rectangle([door_x - 8, y1 - 22, door_x + 8, y1], fill=c("#5E3A1E"), outline=OUT)
        d.point((door_x + 4, y1 - 11), fill=c("#E9C46A"))
    for wx in (x0 + 18, x1 - 30):
        wy = y0 + roof_h + 8
        d.rectangle([wx, wy, wx + 12, wy + 12], fill=c("#F2D58A"), outline=OUT)
        d.line([(wx + 6, wy), (wx + 6, wy + 12)], fill=OUT)
        d.line([(wx, wy + 6), (wx + 12, wy + 6)], fill=OUT)
    # hanging sign
    sx, sy = door_x + 14, y1 - 30
    d.line([(sx, sy - 4), (sx + 14, sy - 4)], fill=OUT)
    d.rectangle([sx + 2, sy, sx + 14, sy + 10], fill=c("#8E6A44"), outline=OUT)
    sign(sx + 8, sy + 5)
    wall(tx, ty, tw, th)


def sign_bag(x, y):
    d.ellipse([x - 3, y - 2, x + 3, y + 4], fill=c("#E9C46A"))


def sign_anvil(x, y):
    d.rectangle([x - 4, y - 1, x + 4, y + 1], fill=c("#B8BEC6")); d.rectangle([x - 1, y + 1, x + 1, y + 4], fill=c("#B8BEC6"))


def sign_coin(x, y):
    d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=c("#F0C24C"), outline=c("#8E6A2E"))


def sign_star(x, y):
    d.polygon([(x, y - 4), (x + 1, y - 1), (x + 4, y), (x + 1, y + 1), (x, y + 4), (x - 1, y + 1), (x - 4, y), (x - 1, y - 1)], fill=c("#C8A0F0"))


RED_ROOF = [c("#D06050"), c("#A8402F"), c("#7A2A1E")]
BLUE_ROOF = [c("#6A8EC0"), c("#3E5E8E"), c("#2A4066")]
GREEN_ROOF = [c("#7AAE5A"), c("#4E7E36"), c("#345A24")]
PURPLE_ROOF = [c("#9A7AC0"), c("#6A4E8E"), c("#4A3466")]

house(8, 8, 9, 7, RED_ROOF, sign_bag)        # Mercado
house(31, 8, 9, 7, GREEN_ROOF, sign_anvil)   # Ferreiro
house(8, 28, 9, 7, BLUE_ROOF, sign_coin)     # Banco
house(31, 28, 9, 7, PURPLE_ROOF, sign_star)  # Loja de magia

# anvil next to the smithy
ax, ay = 41 * T + 4, 13 * T + 4
d.rectangle([ax, ay + 4, ax + 18, ay + 9], fill=c("#5A5F66"), outline=OUT)
d.rectangle([ax + 5, ay + 9, ax + 13, ay + 16], fill=c("#4A4E54"), outline=OUT)
walls.append([ax, ay + 4, 18, 12])

# mission board left of the plaza
bx, by = 15 * T, 18 * T
d.rectangle([bx + 2, by + 10, bx + 4, by + 30], fill=c("#5E3A1E"))
d.rectangle([bx + 24, by + 10, bx + 26, by + 30], fill=c("#5E3A1E"))
d.rectangle([bx, by, bx + 28, by + 20], fill=c("#8E6A44"), outline=OUT)
for px, py in [(bx + 4, by + 3), (bx + 15, by + 4), (bx + 6, by + 11)]:
    d.rectangle([px, py, px + 8, py + 6], fill=c("#EDE4D0"), outline=c("#5E3A1E"))
walls.append([bx, by + 14, 28, 16])


# ---------------------------------------------------------------- trees and fence
def tree(px, py, big=False):
    r = 13 if big else 10
    d.rectangle([px - 2, py, px + 2, py + 10], fill=c("#5E3A1E"), outline=OUT)
    d.ellipse([px - r, py - r * 2 + 4, px + r, py + 4], fill=c("#2E5A22"), outline=OUT)
    d.ellipse([px - r + 3, py - r * 2 + 6, px + r - 5, py - 2], fill=c("#3E7A2C"))
    d.point((px - 3, py - r), fill=c("#6EA84E"))


for tx in range(0, W):
    for ty in (0, 1, H - 2, H - 1):
        tree(tx * T + 8 + rng.randint(-2, 2), ty * T + 10, rng.random() < .3)
for ty in range(2, H - 2):
    for tx in (0, 1, W - 2, W - 1):
        tree(tx * T + 8 + rng.randint(-2, 2), ty * T + 10, rng.random() < .3)
wall(0, 0, W, 2); wall(0, H - 2, W, 2); wall(0, 0, 2, H); wall(W - 2, 0, 2, H)

# a few trees and flowers around
for px, py in [(5 * T, 20 * T), (6 * T, 24 * T), (42 * T, 19 * T), (43 * T, 24 * T), (20 * T, 32 * T), (28 * T, 33 * T)]:
    tree(px, py, True)
    walls.append([px - 6, py - 4, 12, 12])
for _ in range(90):
    tx, ty = rng.randrange(3, W - 3), rng.randrange(3, H - 3)
    px, py = tx * T + rng.randrange(T), ty * T + rng.randrange(T)
    if img.getpixel((px, py))[:3] in [g[:3] for g in GRASS]:
        d.point((px, py), fill=rng.choice([c("#F0D060"), c("#E07A8A"), c("#F2F2F2")]))

# fence along the north road with a gap for the portal path
for tx in range(3, W - 3):
    if cx - 3 <= tx <= cx + 3:
        continue
    x, y = tx * T, 5 * T + 6
    d.rectangle([x, y, x + T - 1, y + 2], fill=c("#8E6A44"), outline=OUT)
    d.rectangle([x + 6, y - 6, x + 9, y + 8], fill=c("#7A5636"), outline=OUT)
wall(3, 5, cx - 3 - 3, 1); wall(cx + 4, 5, W - 3 - (cx + 4), 1)

# ---------------------------------------------------------------- portal plinth
px, py = cx * T + T // 2, 4 * T
d.ellipse([px - 30, py - 14, px + 30, py + 14], fill=c("#5A5560"), outline=OUT)
d.ellipse([px - 24, py - 10, px + 24, py + 10], fill=c("#6E6876"))
for a in range(0, 360, 30):
    rx = px + int(math.cos(math.radians(a)) * 27)
    ry = py + int(math.sin(math.radians(a)) * 12)
    d.rectangle([rx - 1, ry - 1, rx + 1, ry + 1], fill=c("#B57CF0"))

img.save(os.path.join(ROOT, "assets", "world", "hub_map.png"))


# ---------------------------------------------------------------- sprites
def person(name, skin, hair, shirt, pants, extra=None):
    im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    g = ImageDraw.Draw(im)
    g.ellipse([3, 21, 13, 24], fill=(0, 0, 0, 90))
    g.rectangle([5, 16, 7, 22], fill=pants); g.rectangle([8, 16, 10, 22], fill=pants)
    g.rectangle([4, 9, 11, 16], fill=shirt)
    g.rectangle([3, 10, 4, 15], fill=shirt); g.rectangle([11, 10, 12, 15], fill=shirt)
    g.rectangle([5, 3, 10, 9], fill=skin)
    g.rectangle([5, 2, 10, 4], fill=hair); g.point((5, 5), fill=hair); g.point((10, 5), fill=hair)
    g.point((6, 6), fill=OUT); g.point((9, 6), fill=OUT)
    if extra:
        extra(g)
    # outline
    src = im.copy()
    for y in range(24):
        for x in range(16):
            if src.getpixel((x, y))[3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < 16 and 0 <= ny < 24 and src.getpixel((nx, ny))[3] > 120:
                        im.putpixel((x, y), OUT)
                        break
    im.save(os.path.join(ROOT, "assets", "world", f"npc_{name}.png"))


person("merchant", c("#E8B88A"), c("#6E4426"), c("#C0503C"), c("#5E3A1E"),
       lambda g: g.rectangle([4, 13, 11, 16], fill=c("#EDE4D0")))
person("smith", c("#D8A070"), c("#2E2418"), c("#5A5F66"), c("#3A2A1A"),
       lambda g: (g.rectangle([5, 10, 10, 16], fill=c("#7A5636")), g.line([(12, 9), (14, 5)], fill=c("#B8BEC6"))))
person("banker", c("#F0C8A0"), c("#C8A040"), c("#3E5E8E"), c("#2A2A3A"),
       lambda g: g.point((7, 11), fill=c("#F0C24C")))
person("mage", c("#E8C8A8"), c("#EDE4D0"), c("#6A4E8E"), c("#4A3466"),
       lambda g: g.polygon([(4, 3), (7, -1), (11, 3)], fill=c("#6A4E8E")))
person("quest", c("#C89068"), c("#8E2A1E"), c("#4E7E36"), c("#5E3A1E"),
       lambda g: g.line([(13, 4), (13, 22)], fill=c("#8E6A44")))
person("guard", c("#E0B090"), c("#4A3020"), c("#9CA4AE"), c("#5A5F66"),
       lambda g: (g.rectangle([5, 1, 10, 4], fill=c("#9CA4AE")), g.line([(13, 0), (13, 20)], fill=c("#8E6A44"))))

# portal swirl, drawn in rings so it can be rotated in game
p = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
g = ImageDraw.Draw(p)
for r, col in [(30, c("#4A2A7A", 120)), (25, c("#6A3EB0", 170)), (19, c("#8E5ED8", 210)), (13, c("#B48CF0", 230)), (7, c("#E8D8FF", 255))]:
    g.ellipse([32 - r, 32 - r, 32 + r, 32 + r], fill=col)
for a in range(0, 360, 20):
    for k in range(6):
        rr = 6 + k * 4
        ang = math.radians(a + k * 18)
        x, y = 32 + math.cos(ang) * rr, 32 + math.sin(ang) * rr
        g.point((int(x), int(y)), fill=c("#F2E8FF"))
p.save(os.path.join(ROOT, "assets", "world", "portal.png"))

# ---------------------------------------------------------------- layout
layout = {
    "tile": T,
    "size": [W * T, H * T],
    "spawn": [cx * T + 8, 28 * T],
    "walls": walls,
    "portal": [px, py],
    "npcs": [
        {"id": "merchant", "name": "Mercador Bruno", "pos": [12 * T + 8, 16 * T + 4], "role": "shop", "merchant": "general",
         "greeting": "Bem-vindo! Poções, cordas, anéis e amuletos. Quer dar uma olhada?"},
        {"id": "smith", "name": "Ferreira Tália", "pos": [36 * T + 8, 16 * T + 4], "role": "shop", "merchant": "smith",
         "greeting": "Armas e armaduras feitas aqui mesmo, na forja. Escolha com calma."},
        {"id": "banker", "name": "Banqueira Odete", "pos": [12 * T + 8, 26 * T + 12], "role": "bank",
         "greeting": "Ouro guardado no banco não se perde nas caçadas. Quer depositar ou sacar?"},
        {"id": "mage", "name": "Maga Selene", "pos": [36 * T + 8, 26 * T + 12], "role": "shop", "merchant": "magic",
         "greeting": "Varinhas, bastões e grimórios para quem usa magia."},
        {"id": "quest", "name": "Mestra Iara", "pos": [17 * T + 8, 21 * T + 4], "role": "quests",
         "greeting": "Tenho missões para quem tem coragem. E uma recompensa por dia para quem aparece."},
        {"id": "guard", "name": "Guarda Rui", "pos": [cx * T - 30, 7 * T], "role": "talk",
         "greeting": "O portal leva às terras de caça. Novas regiões abrem conforme você fica mais forte."},
    ],
}
with open(os.path.join(ROOT, "data", "world", "hub_layout.json"), "w", encoding="utf-8") as fh:
    json.dump(layout, fh, ensure_ascii=False, indent=1)
print("map", img.size, "walls", len(walls))
