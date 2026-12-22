extends Node
## Keeps the game content (items, merchants, vocations, spells and talents) in step with the
## server. At start it uses the last copy saved on this device, or the
## items.json that ships with the game when there is none. Then it asks the
## server for the content version and downloads everything only when the
## number changed. When the server can't be reached the game keeps what it has.

const DEFAULT_CACHE_PATH := "user://content.json"

## Where the last downloaded content is kept. A variable so tests can use
## their own file.
var cache_path := DEFAULT_CACHE_PATH
## Version in use; 0 means the file that ships with the game.
var version := 0
## Vocations, spells and talents of the last answer from the server, as the
## server sends them. Empty until an answer with them is applied; the game
## still reads its own files for these until phase 3 part 3 switches it over.
var vocations: Dictionary = {}
var spells: Dictionary = {}
var talents: Dictionary = {}
var _refreshing := false


func _ready() -> void:
	load_cache()
	check_for_updates.call_deferred()


## Asks at start and again on entering the town, because the server may still
## be waking up the first time. One small request when nothing changed.
func check_for_updates() -> void:
	# Headless runs are tests and tools: they must not depend on the network.
	if DisplayServer.get_name() != "headless":
		await refresh()


## Uses the copy saved on this device, if there is a good one.
func load_cache() -> bool:
	if not FileAccess.file_exists(cache_path):
		return false
	var file := FileAccess.open(cache_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed is Dictionary and apply(parsed)


## Asks the server for the version and downloads the content when it changed.
## Returns true when new content was applied.
func refresh() -> bool:
	if _refreshing:
		return false
	var api := get_node_or_null("/root/ApiClient")
	if api == null:
		return false
	_refreshing = true
	var changed := false
	var head: Dictionary = await api.request("GET", "/content/version", null, false)
	if head.get("ok", false) and head.get("data") is Dictionary:
		var remote := int(head["data"].get("version", 0))
		# 0: the server has no content yet, so the file that ships stays.
		if remote > 0 and remote != version:
			var full: Dictionary = await api.request("GET", "/content", null, false)
			if full.get("ok", false) and full.get("data") is Dictionary and apply(full["data"]):
				save_cache(full["data"])
				changed = true
	_refreshing = false
	return changed


## Puts the content in use and tells the rest of the game.
func apply(data: Dictionary) -> bool:
	if not ItemDatabase.apply_content(data):
		return false
	version = ItemDatabase.content_version()
	vocations = data["vocations"] if data.get("vocations") is Dictionary else {}
	spells = data["spells"] if data.get("spells") is Dictionary else {}
	talents = data["talents"] if data.get("talents") is Dictionary else {}
	var events := get_node_or_null("/root/GameEvents")
	if events != null:
		events.content_updated.emit(version)
	return true


func save_cache(data: Dictionary) -> void:
	var file := FileAccess.open(cache_path, FileAccess.WRITE)
	if file == null:
		push_warning("ContentService: cannot write %s" % cache_path)
		return
	file.store_string(JSON.stringify(data))
