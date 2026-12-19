#!/usr/bin/env python3
"""Gives the exported game pack a name that changes with every build.

Browsers keep files like index.pck in their cache, so after a new export a
player could still load the old game. This renames index.pck to
index-<hash>.pck, points GODOT_CONFIG at it (mainPack) and adds the same hash
to index.js, so every build is fetched fresh.

A page the browser kept from an earlier visit still asks for the old pack,
which is no longer on the site; the server answers with something else and
the engine stops with "memory access out of bounds". So the page also gets a
small guard: it checks that its pack is there and, if not (or if the engine
fails to start), loads a fresh copy of the page once.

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
GUARD = """<meta http-equiv="Cache-Control" content="no-cache, must-revalidate">
<script>
(function () {
	var pack = "%s";
	var key = "tibia_fresh_reload";
	function reloadFresh() {
		if (sessionStorage.getItem(key)) return;
		sessionStorage.setItem(key, "1");
		var url = new URL(location.href);
		url.searchParams.set("v", Date.now());
		location.replace(url.toString());
	}
	fetch(pack, { method: "HEAD", cache: "no-store" }).then(function (r) {
		var type = r.headers.get("content-type") || "";
		if (!r.ok || type.indexOf("text/html") === 0) reloadFresh();
		else sessionStorage.removeItem(key);
	}).catch(function () {});
	function onFailure(message) {
		if (String(message || "").indexOf("memory access out of bounds") >= 0) reloadFresh();
	}
	window.addEventListener("error", function (e) { onFailure(e.message); });
	window.addEventListener("unhandledrejection", function (e) { onFailure(e.reason && (e.reason.message || e.reason)); });
})();
</script>
""" % new_name
html = html.replace('<script src="index.js"></script>', GUARD + f'<script src="index.js?v={digest}"></script>')
html_path.write_text(html)
print(new_name)
