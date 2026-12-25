"""Makes the icons of the fields and the supreme spells (64x64) from a frame of
their own effects, on the framed background of the other spell icons. Supreme
spells get a wider golden frame with a gem in each corner.

Run from the project root, after build_painted_spells.py:
    python3 tools/ui_art/build_field_and_supreme_icons.py
"""
from PIL import Image, ImageDraw

from generate_spell_icons import tile

SIZE = 64
INSIDE = 52
GOLD, LIGHT_GOLD, INK = (222, 168, 62, 255), (255, 232, 150, 255), (40, 22, 8, 255)
GEM = {"physical": (226, 58, 58, 255), "holy": (255, 246, 190, 255), "ice": (120, 214, 250, 255),
       "earth": (120, 206, 80, 255), "energy": (190, 120, 255, 255), "death": (170, 80, 190, 255)}
SHARED = "effects/sprites/spells/"

## spell: (class, background, supreme, [(sheet, frame, share of the icon), back to front])
ICONS = {
    "laminas_em_volta": ("knight", "physical", False, [("flying_sword", 3, 1.0)]),
    "furacao_de_aco": ("knight", "physical", True, [("blade_storm", 3, 1.1), ("flying_sword", 2, 0.7)]),
    "terra_partida": ("knight", "physical", True, [("ground_break", 4, 1.15)]),
    "circulo_de_flechas": ("paladin", "physical", False, [("heavy_arrow", 3, 1.1)]),
    "chuva_de_flechas": ("paladin", "physical", True, [("arrow_rain", 3, 1.15)]),
    "juizo_de_luz": ("paladin", "holy", True, [("holy_blast", 3, 1.15)]),
    "espinhos_do_chao": ("druid", "earth", False, [("thorn_ball", 2, 1.3)]),
    "era_do_gelo": ("druid", "ice", True, [(SHARED + "frost_nova", 7, 1.1), (SHARED + "ice_spikes_large", 5, 0.8)]),
    "furia_da_mata": ("druid", "earth", True, [(SHARED + "nature_raise", 7, 1.0), ("thorn_ball", 2, 1.0)]),
    "punhos_de_forca": ("sorcerer", "physical", False, [("force_fist", 1, 1.25)]),
    "tempestade_sombria": ("sorcerer", "energy", True, [("storm_burst", 4, 1.1), (SHARED + "lightning_strike", 3, 0.9)]),
    "colheita_de_almas": ("sorcerer", "death", True, [("shadow_vortex", 3, 1.1), ("dark_skull", 2, 0.85)]),
}


def picture(vocation, sheet, frame, share):
    path = sheet if "/" in sheet else f"abilities/spells/{vocation}/effects/{sheet}"
    strip = Image.open(path + ".png").convert("RGBA")
    side = strip.height
    one = strip.crop((frame * side, 0, (frame + 1) * side, side))
    one = one.crop(one.getbbox())
    scale = INSIDE * share / max(one.size)
    small = (max(1, round(one.width * scale)), max(1, round(one.height * scale)))
    return one.resize(small, Image.NEAREST if scale >= 1.0 else Image.LANCZOS)


def golden_frame(icon, gem):
    draw = ImageDraw.Draw(icon)
    for inset, color in enumerate((INK, LIGHT_GOLD, GOLD, GOLD, INK)):
        draw.rectangle([inset, inset, SIZE - 1 - inset, SIZE - 1 - inset], outline=color)
    for x in (5, SIZE - 6):
        for y in (5, SIZE - 6):
            draw.polygon([(x - 5, y), (x, y - 5), (x + 5, y), (x, y + 5)], fill=gem, outline=INK)


def main():
    for spell, (vocation, element, supreme, layers) in ICONS.items():
        icon = tile(element, SIZE)
        inside = Image.new("RGBA", (INSIDE, INSIDE))
        for layer in layers:
            piece = picture(vocation, *layer)
            at = ((INSIDE - piece.width) // 2, (INSIDE - piece.height) // 2)
            whole = Image.new("RGBA", inside.size)
            whole.paste(piece, at)
            inside.alpha_composite(whole)
        icon.alpha_composite(inside, ((SIZE - INSIDE) // 2,) * 2)
        if supreme:
            golden_frame(icon, GEM[element])
        icon.save(f"abilities/spells/{vocation}/icons/{spell}.png")
    print(f"{len(ICONS)} icons written")


if __name__ == "__main__":
    main()
