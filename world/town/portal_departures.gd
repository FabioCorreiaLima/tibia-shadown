extends Node2D
class_name PortalDepartures
## The countdowns shown above the town portal: the local player's and the ones
## the server tells us about for other players in town. They are only a
## notice; the stage is entered and checked through NetworkManager.enter_stage.

const LOCAL_ID := 0
const LINE_HEIGHT := 12.0
## Over the gate, clear of the buttons at the top of the screen.
const TOP := -44.0

var _entries: Dictionary = {}   # id -> {label, name, title, ends_at}


## Starts or replaces a countdown. `id` 0 is the local player.
func show_countdown(id: int, player_name: String, stage_title: String, seconds: float) -> void:
	remove(id)
	var label := Label.new()
	label.name = "Departure_%d" % id
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#F4E2A0") if id == LOCAL_ID else Color("#E8D8FF"))
	label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2(0.5, 0.5)
	label.size = Vector2(440, 24)
	label.position = Vector2(-110, TOP)
	label.z_index = 21
	add_child(label)
	_entries[id] = {
		"label": label,
		"name": player_name,
		"title": stage_title,
		"ends_at": _now() + seconds,
	}
	_layout_lines()
	_refresh_texts()


func remove(id: int) -> void:
	var entry: Dictionary = _entries.get(id, {})
	if entry.is_empty():
		return
	_entries.erase(id)
	var label: Label = entry["label"]
	if is_instance_valid(label):
		label.queue_free()
	_layout_lines()


func has_countdown(id: int) -> bool:
	return _entries.has(id)


func count() -> int:
	return _entries.size()


## Seconds left on a countdown, or -1 when there is none.
func seconds_left(id: int) -> float:
	var entry: Dictionary = _entries.get(id, {})
	if entry.is_empty():
		return -1.0
	return maxf(float(entry["ends_at"]) - _now(), 0.0)


func _process(_delta: float) -> void:
	if _entries.is_empty():
		return
	# Other players' notices vanish a moment after their time is up; the
	# server's "left" message usually removes them first.
	for id in _entries.keys():
		if id != LOCAL_ID and seconds_left(id) <= 0.0 and _now() > float(_entries[id]["ends_at"]) + 1.5:
			remove(id)
	_refresh_texts()


func _refresh_texts() -> void:
	for id in _entries:
		var entry: Dictionary = _entries[id]
		var secs := ceili(seconds_left(id))
		var where := str(entry["title"])
		if id == LOCAL_ID:
			entry["label"].text = "Você vai para %s em %d" % [where, secs] if secs > 0 else "Entrando em %s" % where
		else:
			entry["label"].text = "%s vai para %s em %d" % [entry["name"], where, secs] if secs > 0 else "%s entrou em %s" % [entry["name"], where]


func _layout_lines() -> void:
	var i := 0
	for id in _entries:
		var label: Label = _entries[id]["label"]
		if is_instance_valid(label):
			label.position.y = TOP - LINE_HEIGHT * i
		i += 1


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
