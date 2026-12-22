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
fails to start), loads a fresh copy of the page once. If the engine still
fails, the error box also shows the browser, the GPU, the error's stack and
the engine's last messages, so a screenshot from a phone says where it broke.

The pack's name also goes to pack.txt. An open page reads it now and then: when
the name is another one, the site has a new game, and window.gameUpdate tells the
running game so (ui/scripts/update_notice.gd shows the button). Only a change in
the game itself counts, not a new version of the server.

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
	var lines = [];
	var shown = false;
	var lastError = null;
	// Keeps the engine's last messages, so a failure on a phone can be read
	// from a screenshot of the page.
	["log", "warn", "error"].forEach(function (level) {
		var original = console[level];
		console[level] = function () {
			var text = Array.prototype.join.call(arguments, " ");
			if (text.trim()) lines.push(text.slice(0, 160));
			if (lines.length > 12) lines.shift();
			var result = original.apply(console, arguments);
			if (level === "error") {
				var failure = Array.prototype.find.call(arguments, function (a) { return a instanceof Error; });
				if (failure) lastError = failure;
			}
			return result;
		};
	});
	function gpu() {
		try {
			var gl = document.createElement("canvas").getContext("webgl2");
			var info = gl && gl.getExtension("WEBGL_debug_renderer_info");
			return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : (gl ? "webgl2" : "sem webgl2");
		} catch (err) { return "?"; }
	}
	function openFresh() {
		var url = new URL(location.href);
		url.searchParams.set("v", Date.now());
		location.replace(url.toString());
	}
	function reloadFresh() {
		if (sessionStorage.getItem(key)) return false;
		sessionStorage.setItem(key, "1");
		openFresh();
		return true;
	}
	// For the game: is there a newer one on the site, and the way to open it.
	window.gameUpdate = { ready: false, open: openFresh };
	var lastCheck = 0;
	function checkUpdate() {
		if (window.gameUpdate.ready || document.hidden || Date.now() - lastCheck < 60000) return;
		lastCheck = Date.now();
		fetch("pack.txt?t=" + lastCheck, { cache: "no-store" }).then(function (r) {
			return r.ok ? r.text() : "";
		}).then(function (text) {
			var latest = text.trim();
			if (/^index-[0-9a-f]+[.]pck$/.test(latest) && latest !== pack) window.gameUpdate.ready = true;
		}).catch(function () {});
	}
	setInterval(checkUpdate, 300000);
	// Coming back to a tab left open, the most common way to be on an old game.
	document.addEventListener("visibilitychange", checkUpdate);
	function showDetails(message, stack) {
		if (shown) return;
		shown = true;
		setTimeout(function () {
			var box = document.createElement("pre");
			box.style.cssText = "position:fixed;left:8px;right:8px;bottom:8px;z-index:9999;max-height:45vh;overflow:auto;margin:0;padding:8px;background:rgba(0,0,0,0.85);color:#eee;font-size:10px;line-height:1.3;text-align:left;white-space:pre-wrap;word-break:break-all;border:1px solid #a33;border-radius:6px";
			box.textContent = [
				"pacote: " + pack,
				"navegador: " + navigator.userAgent,
				"memoria: " + (navigator.deviceMemory || "?") + " GB, gpu: " + gpu(),
				"erro: " + message,
				String(stack || "").split("\\n").slice(0, 8).join("\\n"),
				"--- ultimas linhas ---",
			].concat(lines).join("\\n");
			document.body.appendChild(box);
		}, 300);
	}
	fetch(pack, { method: "HEAD", cache: "no-store" }).then(function (r) {
		var type = r.headers.get("content-type") || "";
		if (!r.ok || type.indexOf("text/html") === 0) reloadFresh();
	}).catch(function () {});
	// The game started and ran for a while: a later failure may reload again.
	setTimeout(function () { if (!shown) sessionStorage.removeItem(key); }, 60000);
	function onFailure(message, stack) {
		var text = String(message || "");
		if (text.indexOf("memory access out of bounds") >= 0 && reloadFresh()) return;
		showDetails(text, stack);
	}
	// The page's own failure handler catches the engine's error, logs it and
	// writes it in #status-notice; no window event fires. Watch that box.
	document.addEventListener("DOMContentLoaded", function () {
		var notice = document.getElementById("status-notice");
		if (!notice) return;
		new MutationObserver(function () {
			if (!notice.textContent.trim()) return;
			onFailure(lastError ? lastError.message : notice.textContent, lastError && lastError.stack);
		}).observe(notice, { childList: true, subtree: true, characterData: true });
	});
	// Only a crash of the engine itself counts; other page errors are harmless.
	function isCrash(message) {
		return /memory access out of bounds|RuntimeError|unreachable/.test(String(message || ""));
	}
	window.addEventListener("error", function (e) {
		if (isCrash(e.message)) onFailure(e.message, e.error && e.error.stack);
	});
	window.addEventListener("unhandledrejection", function (e) {
		var r = e.reason || {};
		if (isCrash(r.message || r)) onFailure(r.message || r, r.stack);
	});
})();
</script>
""" % new_name
html = html.replace('<script src="index.js"></script>', GUARD + f'<script src="index.js?v={digest}"></script>')
html_path.write_text(html)
(folder / "pack.txt").write_text(new_name + "\n")
print(new_name)
