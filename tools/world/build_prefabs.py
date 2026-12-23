#!/usr/bin/env python3
"""Draws every stage object once and writes it as a reusable Godot scene.

  world/prefabs/props/art/<name>.png   the art
  world/prefabs/props/<name>.tscn      a PrefabProp scene: sprite with its foot
                                       on the node, a solid footprint on layer 1
                                       where the object blocks, and its light
                                       or sway
  world/prefabs/props/catalog.json     every prefab with its size and settings

The drawings and footprints come from build_church_stages.py and
build_wild_stages.py; lights and sway are set here.

Run from the repository root:  python3 tools/world/build_prefabs.py
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
import build_church_stages as church  # noqa: E402
import build_wild_stages as wild  # noqa: E402
import build_theme_stages as theme  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "world", "prefabs", "props")
ART = os.path.join(OUT, "art")
RES = "res://world/prefabs/props"

# name -> (r, g, b, height as a share of the art from the foot (None = near the top), flicker)
LIGHTS = {
    "candelabra": ((1.0, 0.72, 0.32), None, True),
    "lamp": ((1.0, 0.82, 0.45), None, True),
    "altar": ((0.45, 0.78, 1.0), None, False),
    "fountain": ((0.55, 0.85, 1.0), None, False),
    "candelabra_night": ((0.55, 1.0, 0.45), None, True),
    "lamp_night": ((0.55, 1.0, 0.45), None, True),
    "altar_night": ((0.75, 0.45, 1.0), None, False),
    "dock_lamp": ((1.0, 0.8, 0.45), None, True),
    "brazier": ((1.0, 0.55, 0.2), None, True),
    "lava_vent": ((1.0, 0.5, 0.15), 0.55, True),
    "glowcaps": ((0.45, 0.8, 1.0), 0.55, False),
    "glowcaps_pink": ((1.0, 0.55, 0.9), 0.55, False),
    "mine_lantern": ((1.0, 0.8, 0.45), None, True),
    "crystal_violet": ((0.75, 0.5, 1.0), 0.55, False),
    "crystal_cluster": ((0.75, 0.5, 1.0), 0.5, False),
    "crystal_cluster_blue": ((0.5, 0.82, 1.0), 0.5, False),
    "ember_rock": ((1.0, 0.5, 0.15), 0.5, True),
    "fire_pillar": ((1.0, 0.55, 0.2), None, True),
    "mushroom_blue": ((0.6, 0.9, 1.0), 0.55, False),
    "mushroom_violet": ((0.85, 0.65, 1.0), 0.55, False),
    "crystal": ((0.5, 0.88, 1.0), 0.55, False),
    "crystal_gold": ((1.0, 0.85, 0.45), 0.55, False),
    "obelisk": ((0.55, 0.85, 1.0), 0.75, False),
    "wind_shrine": ((0.6, 0.9, 1.0), 0.55, False),
    "toxic_bubbles": ((0.6, 1.0, 0.35), 0.5, False),
    "ice_block": ((0.7, 0.9, 1.0), 0.5, False),
    "ice_spike": ((0.75, 0.95, 1.0), 0.55, False),
    "candles": ((1.0, 0.78, 0.4), None, True),
    "soul_brazier": ((0.4, 1.0, 0.7), None, True),
    "necro_obelisk": ((0.5, 1.0, 0.7), 0.5, False),
    "stone_brazier": ((1.0, 0.6, 0.25), 0.75, True),
    "rune_stone": ((0.45, 0.82, 1.0), 0.5, False),
    "furnace": ((1.0, 0.55, 0.2), 0.25, True),
    "orc_campfire": ((1.0, 0.6, 0.25), 0.5, True),
    "orc_meat_spit": ((1.0, 0.6, 0.25), 0.25, True),
}
SWAY = {
    "banner": 0.07, "tree": 0.025, "plant": 0.05, "flowers": 0.06, "hedge": 0.015,
    "hedge_long": 0.01, "palm": 0.035, "palm_b": 0.035, "fern": 0.08,
    "sky_banner": 0.08, "broken_mast": 0.012, "dark_tree": 0.015, "dark_tree_b": 0.015,
    "bush": 0.03, "bush_b": 0.03, "reeds": 0.09, "snow_pine": 0.012, "dwarf_banner": 0.05, "orc_banner": 0.07,
}


def node_name(name):
    return "".join(part.capitalize() for part in re.split(r"[_\W]+", name) if part)


def write_scene(name, w, h, foot, frames=1):
    ext = [
        f'[ext_resource type="Script" path="res://world/prefabs/prefab_prop.gd" id="1_script"]',
        f'[ext_resource type="Texture2D" path="{RES}/art/{name}.png" id="2_art"]',
    ]
    sub = []
    if foot:
        sub.append(f'[sub_resource type="RectangleShape2D" id="RectangleShape2D_foot"]\nsize = Vector2({foot[0]}, {foot[1]})\n')
    root = [f'[node name="{node_name(name)}" type="Node2D"]', 'script = ExtResource("1_script")']
    info = {"size": [w, h], "solid": foot}
    if name in LIGHTS:
        (r, g, b), share, flicker = LIGHTS[name]
        top = 6 if name.startswith("altar") or name == "fountain" else 3
        height = h * share if share is not None else h - top
        size = max(0.5, min(1.4, w / 32.0))
        root += [f"light_color = Color({r}, {g}, {b}, 1)", f"light_height = {height:.1f}", f"light_size = {size:.2f}"]
        if flicker:
            root.append("light_flicker = true")
        info["light"] = [r, g, b]
    if name in SWAY:
        root.append(f"sway = {SWAY[name]}")
        info["sway"] = SWAY[name]
    if frames > 1:
        root.append("frame_rate = 8.0")
        info["frames"] = frames
    nodes = root + ["", '[node name="Sprite" type="Sprite2D" parent="."]', "texture_filter = 1",
                    'texture = ExtResource("2_art")', "centered = false", f"offset = Vector2({-(w // 2)}, {-h})"]
    if frames > 1:
        nodes.append(f"hframes = {frames}")
    if foot:
        nodes += ["", '[node name="Solid" type="StaticBody2D" parent="."]', "collision_mask = 0",
                  "", '[node name="Shape" type="CollisionShape2D" parent="Solid"]',
                  f"position = Vector2(0, {-foot[2] - foot[1] / 2})", 'shape = SubResource("RectangleShape2D_foot")']
    steps = 3 + (1 if foot else 0)
    text = f"[gd_scene load_steps={steps} format=3]\n\n" + "\n".join(ext) + "\n\n" + "\n".join(sub) + ("\n" if sub else "") + "\n".join(nodes) + "\n"
    with open(os.path.join(OUT, f"{name}.tscn"), "w", encoding="utf-8") as fh:
        fh.write(text)
    return info


def main():
    os.makedirs(ART, exist_ok=True)
    # The objects cut from packs have their own tool: build_pack_stages.py.
    with open(os.path.join(OUT, "catalog.json"), encoding="utf-8") as fh:
        catalog = {name: info for name, info in json.load(fh).items() if "source" in info}
    for table in (church.PROP_ART, wild.PROP_ART, theme.PROP_ART):
        for name, (draw, foot) in table.items():
            assert name not in catalog, f"two props named {name}"
            img = draw()
            img.save(os.path.join(ART, f"{name}.png"))
            catalog[name] = write_scene(name, img.width, img.height, foot)
    with open(os.path.join(OUT, "catalog.json"), "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, indent=1, sort_keys=True)
    print("prefabs written:", len(catalog))


if __name__ == "__main__":
    main()
