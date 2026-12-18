#!/usr/bin/env python3
"""Gives the exported game pack a name that changes with every build.

Browsers keep files like index.pck in their cache, so after a new export a
player could still load the old game. This renames index.pck to
index-<hash>.pck, points GODOT_CONFIG at it (mainPack) and adds the same hash
to index.js, so every build is fetched fresh.

Usage: python3 tools/web/cache_bust.py <export folder>
"""
import hashlib
import json
import re
import sys
from pathlib import Path

folder = Path(sys.argv[1])
pack = folder / "index.pck"
digest = hashlib.sha256(pack.read_bytes()).hexdigest()[:10]
new_name = f"index-{digest}.pck"
pack.rename(folder / new_name)

html_path = folder / "index.html"
html = html_path.read_text()
match = re.search(r"const GODOT_CONFIG = (\{.*?\});", html)
if not match:
    sys.exit("GODOT_CONFIG not found in index.html")
config = json.loads(match.group(1))
sizes = config.get("fileSizes", {})
sizes[new_name] = sizes.pop("index.pck", (folder / new_name).stat().st_size)
config["mainPack"] = new_name
html = html.replace(match.group(1), json.dumps(config, separators=(",", ":")))
html = html.replace('<script src="index.js"></script>', f'<script src="index.js?v={digest}"></script>')
html_path.write_text(html)
print(new_name)
