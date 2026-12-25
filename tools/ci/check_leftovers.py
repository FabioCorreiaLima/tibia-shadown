#!/usr/bin/env python3
"""Fails when the repository has leftovers: orphan .import/.uid files, temporary
files, files of the game that nothing uses, and code that nothing calls.

A file counts as used when some script, scene or data names it: by its path, its
name, its uid or, for names put together in code, the name without the extension
or one of the PATTERNS below. When a new kind of name is put together in code,
add its pattern here.

Usage: python3 tools/ci/check_leftovers.py
"""
import collections
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEXT = re.compile(r"\.(gd|tscn|tres|json|godot|py|ts|sh|yml|yaml|cfg|sql|html|js|mjs|gdshader)$")
ASSET = re.compile(r"\.(png|jpg|webp|svg|gif|ogg|wav|mp3|ttf|otf|gd|tscn|tres|gdshader|json)$")
JUNK = re.compile(r"(\.bak|\.tmp|\.orig|\.rej|\.log|~|\.DS_Store|Thumbs\.db)$")
OUTSIDE = ("tibia-back-end/", "tests/", "tools/", "third_party/", ".claude/")
# Names built in code: the folder, and what the file names look like.
PATTERNS = {
    "audio/combat/": r"\w+_\d",
    "effects/sprites/portals/": r"\w+_(portal|rift)_(open|idle|close)|\w+_rune_(\d|circle)|\w+_teleport|\w+_spawn_(warning|pop)",
    "effects/sprites/spells/": r"\w+_(raise|bubble|break|start|loop|end)",
    "entities/npcs/portraits/": r"npc_\w+",
    "items/": r"\w+_frames",
    "ui/art/fantasy/": r"button_\w+",
    "ui/art/icons/": r"bar_\w+",
}
# Read by Godot itself, by its name.
KNOWN = {"default_bus_layout.tres"}
CALLED_BY_GODOT = set("""_ready _process _physics_process _input _unhandled_input _unhandled_key_input _gui_input
_draw _init _enter_tree _exit_tree _notification _get_drag_data _can_drop_data _drop_data""".split())


def main():
    out = subprocess.check_output(["git", "ls-files", "-z", "-co", "--exclude-standard"], cwd=ROOT, text=True)
    files = sorted({f for f in out.split("\0") if f and os.path.exists(os.path.join(ROOT, f))})
    known = set(files)
    text = {f: read(f) for f in files if TEXT.search(f)}
    problems = []
    for f in files:
        if f.endswith((".import", ".uid")) and f.rsplit(".", 1)[0] not in known:
            problems.append(f"{f}: its file no longer exists")
        elif JUNK.search(f):
            problems.append(f"{f}: temporary file")
    problems += unused_files(files, text)
    problems += dead_code({f: t for f, t in text.items() if f.endswith((".gd", ".tscn", ".tres"))},
        r"^(?:@\w+(?:\([^)]*\))? )*(?:static )?(?:func|var|const|signal) (\w+)", lambda f: f.endswith(".gd") and not f.startswith("tests/"))
    problems += dead_code({f: t for f, t in text.items() if f.endswith(".ts")},
        r"^export (?:async )?(?:function|const|class|interface|type) (\w+)", lambda f: "/src/" in f)
    print("\n".join(problems) or "No leftovers.")
    return 1 if problems else 0


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8", errors="ignore") as fh:
        return fh.read()


def unused_files(files, text):
    # Which files each word appears in: a file never counts as its own user.
    users = collections.defaultdict(set)
    for f, t in text.items():
        for word in set(re.findall(r"\w+", t)):
            users[word].add(f)
    found = []
    for f in files:
        name = os.path.basename(f)
        stem = name.rsplit(".", 1)[0]
        if not ASSET.search(f) or f.startswith(OUTSIDE) or f in KNOWN:
            continue
        if any(f.startswith(d) and re.fullmatch(p, stem) for d, p in PATTERNS.items()):
            continue
        names = [stem] + uids(f) + (re.findall(r"^class_name (\w+)", text[f], re.M) if f.endswith(".gd") else [])
        if any(users[n] - {f} for n in names if re.fullmatch(r"\w+", n)):
            continue
        # A name with spaces or signs is not one word: look for it as written.
        if not re.fullmatch(r"\w+", stem) and any(name in t for g, t in text.items() if g != f):
            continue
        found.append(f"{f}: nothing uses this file")
    return found


def uids(path):
    for companion in (path + ".import", path + ".uid"):
        if os.path.exists(os.path.join(ROOT, companion)):
            return re.findall(r"uid://(\w+)", read(companion))[:1]
    return re.findall(r'^\[gd_\w+ [^\]]*uid="uid://(\w+)"', read(path), re.M)[:1] if path.endswith((".tscn", ".tres")) else []


def dead_code(text, declaration, is_checked):
    seen = collections.Counter(w for t in text.values() for w in re.findall(r"\w+", t))
    return [f"{f}: nothing uses {name}" for f, t in text.items() if is_checked(f)
        for name in re.findall(declaration, t, re.M) if seen[name] == 1 and name not in CALLED_BY_GODOT]


if __name__ == "__main__":
    sys.exit(main())
