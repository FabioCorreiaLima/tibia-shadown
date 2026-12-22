"""Add Portuguese accented letters and a few symbols to the pixel font ui/theme/Rockboxcond12.ttf.

The original font only has plain ASCII, so on the web build words like
"vocações" showed empty boxes. This script copies each base letter and adds
the accent as 64-unit pixel squares (the font's own pixel size), in the same
2-pixel-thick style as the dot of the "i".

Run from the repository root:
    python3 tools/fonts/add_accents.py
It rewrites the font in place and is safe to run again (existing accented
glyphs are rebuilt).
"""
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen

FONT = "ui/theme/Rockboxcond12.ttf"
PX = 64
LOWER_ACCENT_Y = 640   # same rows as the dot of "i"
UPPER_ACCENT_Y = 832   # one empty row above the capital height

# Accent shapes on a 5-pixel-wide box: (x, row) with row 0 = lower row.
ACCENTS = {
    "acute": [(1, 0), (2, 0), (2, 1), (3, 1)],
    "grave": [(2, 0), (3, 0), (1, 1), (2, 1)],
    "circumflex": [(0, 0), (1, 0), (3, 0), (4, 0), (1, 1), (2, 1), (3, 1)],
    "tilde": [(0, 0), (1, 0), (3, 0), (1, 1), (3, 1), (4, 1)],
    "dieresis": [(0, 0), (1, 0), (3, 0), (4, 0), (0, 1), (1, 1), (3, 1), (4, 1)],
}

# char -> (base letter, accent)
LETTERS = {
    "á": ("a", "acute"), "à": ("a", "grave"), "â": ("a", "circumflex"), "ã": ("a", "tilde"),
    "é": ("e", "acute"), "ê": ("e", "circumflex"),
    "í": ("i", "acute"),
    "ó": ("o", "acute"), "ô": ("o", "circumflex"), "õ": ("o", "tilde"),
    "ú": ("u", "acute"), "ü": ("u", "dieresis"),
    "Á": ("A", "acute"), "À": ("A", "grave"), "Â": ("A", "circumflex"), "Ã": ("A", "tilde"),
    "É": ("E", "acute"), "Ê": ("E", "circumflex"),
    "Í": ("I", "acute"),
    "Ó": ("O", "acute"), "Ô": ("O", "circumflex"), "Õ": ("O", "tilde"),
    "Ú": ("U", "acute"), "Ü": ("U", "dieresis"),
}
CEDILLA = {"ç": "c", "Ç": "C"}
CEDILLA_PIXELS = [(2, -1), (3, -1), (1, -2), (2, -2)]  # rows below the baseline

# Symbols the font lacks: (width in pixels with the space after it, pixels).
SYMBOLS = {
    "•": (5, [(1, 4), (2, 4), (0, 5), (1, 5), (2, 5), (3, 5), (0, 6), (1, 6), (2, 6), (3, 6), (1, 7), (2, 7)]),
    "·": (3, [(0, 5), (1, 5), (0, 6), (1, 6)]),
    "º": (5, [(1, 7), (2, 7), (0, 8), (3, 8), (0, 9), (3, 9), (0, 10), (3, 10), (1, 11), (2, 11),
              (0, 5), (1, 5), (2, 5), (3, 5)]),
    "→": (8, [(x, row) for row in (5, 6) for x in range(7)] + [(4, 8), (4, 7), (5, 7), (4, 4), (5, 4), (4, 3)]),
}


def contours(glyph_set, name):
    pen = RecordingPen()
    glyph_set[name].draw(pen)
    out, cur = [], []
    for op, args in pen.value:
        if op == "moveTo":
            cur = [args[0]]
        elif op == "lineTo":
            cur.append(args[0])
        elif op in ("closePath", "endPath"):
            out.append(cur)
            cur = []
    return out


def add_pixels(pen, pixels, x0, y0):
    for x, row in pixels:
        left, bottom = x0 + x * PX, y0 + row * PX
        pen.moveTo((left, bottom))
        pen.lineTo((left, bottom + PX))
        pen.lineTo((left + PX, bottom + PX))
        pen.lineTo((left + PX, bottom))
        pen.closePath()


def main():
    font = TTFont(FONT)
    glyph_set = font.getGlyphSet()
    cmap = font.getBestCmap()
    glyf, hmtx = font["glyf"], font["hmtx"]
    order = font.getGlyphOrder()

    def put(char, glyph, metrics):
        name = "uni%04X" % ord(char)
        glyf[name] = glyph
        hmtx[name] = metrics
        if name not in order:
            order.append(name)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[ord(char)] = name

    def build(char, base, pixels, x_shift, y0, drop_dot=False):
        base_name = cmap[ord(base)]
        pen = TTGlyphPen(None)
        for contour in contours(glyph_set, base_name):
            if drop_dot and min(y for _, y in contour) >= LOWER_ACCENT_Y:
                continue  # "í" keeps the stem only
            pen.moveTo(contour[0])
            for point in contour[1:]:
                pen.lineTo(point)
            pen.closePath()
        add_pixels(pen, pixels, x_shift, y0)
        put(char, pen.glyph(), hmtx[base_name])

    for char, (base, accent) in LETTERS.items():
        base_name = cmap[ord(base)]
        glyph = glyf[base_name]
        width_px = (glyph.xMax - glyph.xMin) // PX
        pixels = ACCENTS[accent]
        if width_px < 5:
            # Narrow letters (E, I, i): centre the accent and drop what
            # would stick out more than one pixel past the letter.
            offset = (width_px - 5) // 2
            pixels = [(x + offset, r) for x, r in pixels if -1 <= x + offset <= width_px]
        y0 = UPPER_ACCENT_Y if base.isupper() else LOWER_ACCENT_Y
        build(char, base, pixels, glyph.xMin, y0, drop_dot=(base == "i"))

    for char, base in CEDILLA.items():
        glyph = glyf[cmap[ord(base)]]
        build(char, base, CEDILLA_PIXELS, glyph.xMin, 0)

    for char, (width, pixels) in SYMBOLS.items():
        pen = TTGlyphPen(None)
        add_pixels(pen, pixels, 0, 0)
        put(char, pen.glyph(), (width * PX, 0))

    font.setGlyphOrder(order)
    font["maxp"].numGlyphs = len(order)
    font.save(FONT)
    print("added", len(LETTERS) + len(CEDILLA) + len(SYMBOLS), "characters to", FONT)


if __name__ == "__main__":
    main()
