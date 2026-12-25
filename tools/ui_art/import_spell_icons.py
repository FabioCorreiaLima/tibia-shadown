"""Puts the spell icons of the list sent (tibia_spells_completo_2.zip) in the game:
each picture of its images/ folder goes, doubled to 64x64, to the icon of the
spell with that name. The zip stays out of git. Run from the project root:

    python3 tools/ui_art/import_spell_icons.py <folder of the open zip>
"""
import re
import sys
from pathlib import Path

from PIL import Image

SIZE = 64
SPELLS = Path("abilities/spells")
FOLDERS = ("knight", "paladin", "sorcerer", "druid", "shared")


def icons_by_name():
    """The name of each spell of the players -> its icons (two vocations may have one with the same name)."""
    found = {}
    for path in (p for folder in FOLDERS for p in (SPELLS / folder).glob("*.tres")):
        text = path.read_text(encoding="utf-8")
        name = re.search(r'^display_name = "([^"(]+)', text, re.M).group(1).strip()
        icon = re.search(r'path="res://([^"]+/icons/[^"]+\.png)"', text).group(1)
        found.setdefault(name, []).append(Path(icon))
    return found


def main(folder):
    pictures = {p.stem.split("_", 1)[1].replace("_", " "): p for p in (folder / "images").glob("*.png")}
    icons = icons_by_name()
    changed = 0
    for name in sorted(pictures):
        picture = Image.open(pictures[name]).convert("RGBA").resize((SIZE, SIZE), Image.NEAREST)
        for path in icons[name]:
            if not path.exists() or Image.open(path).convert("RGBA").tobytes() != picture.tobytes():
                picture.save(path)
                changed += 1
    print(f"{len(pictures)} pictures, {changed} icons changed")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
