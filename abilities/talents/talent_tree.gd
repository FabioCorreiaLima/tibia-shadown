extends RefCounted
class_name TalentTree
## The talent tree, read from data/talents/talent_tree.json.
## Each node needs its parent before it can be taken. The same file is
## checked by the server when the game saves.

const DATA_PATH := "res://data/talents/talent_tree.json"
const ICON_DIR := "res://abilities/icons/talents/"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(text)
		_data = parsed if parsed is Dictionary else {"nodes": []}
	return _data


static func nodes() -> Array:
	return data().get("nodes", [])


static func get_node_def(node_id: String) -> Dictionary:
	for n in nodes():
		if str(n["id"]) == node_id:
			return n
	return {}


static func icon_for(node_id: String) -> Texture2D:
	var path := ICON_DIR + node_id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func points_for_level(level: int) -> int:
	var per := maxi(1, int(data().get("points_per_levels", 2)))
	return maxi(0, (level - 1) / per)


static func spent_points(spent: Array) -> int:
	var total := 0
	for node_id in spent:
		var n := get_node_def(str(node_id))
		if not n.is_empty():
			total += int(n["cost"])
	return total


static func children_of(node_id: String) -> Array:
	var out: Array = []
	for n in nodes():
		if str(n["parent"]) == node_id:
			out.append(n)
	return out


## Why a node can't be taken now, or "" when it can.
static func block_reason(node_id: String, spent: Array, level: int) -> String:
	var n := get_node_def(node_id)
	if n.is_empty():
		return "unknown"
	if spent.has(node_id):
		return "owned"
	var parent := str(n["parent"])
	if not parent.is_empty() and not spent.has(parent):
		return "parent"
	if level < int(n["level"]):
		return "level"
	if points_for_level(level) - spent_points(spent) < int(n["cost"]):
		return "points"
	return ""


## Keeps only talents that are known, have their parent and fit the points
## the level gives, in the order they were taken. Old saves pass through here.
static func sanitize(spent: Array, level: int) -> Array:
	var budget := points_for_level(level)
	var out: Array = []
	var changed := true
	var pending: Array = []
	for id in spent:
		if not pending.has(str(id)):
			pending.append(str(id))
	while changed:
		changed = false
		for id in pending.duplicate():
			var n := get_node_def(id)
			if n.is_empty():
				pending.erase(id)
				continue
			var parent := str(n["parent"])
			if not parent.is_empty() and not out.has(parent):
				continue
			if level < int(n["level"]):
				continue
			if spent_points(out) + int(n["cost"]) > budget:
				continue
			out.append(id)
			pending.erase(id)
			changed = true
	return out


## Sum of the bonuses of the talents taken, by bonus name.
static func bonuses(spent: Array) -> Dictionary:
	var total := {}
	for id in spent:
		var n := get_node_def(str(id))
		if n.is_empty():
			continue
		var b: Dictionary = n.get("bonus", {})
		for key in b.keys():
			total[key] = float(total.get(key, 0.0)) + float(b[key])
	return total


static func current_bonuses() -> Dictionary:
	var class_id := ""
	if ClassManager.current_class != null:
		class_id = ClassManager.current_class.id
	if class_id.is_empty():
		return {}
	var saved: Variant = SaveManager.get_class_stat(class_id, "spent_talents", [])
	return bonuses(saved if saved is Array else [])
