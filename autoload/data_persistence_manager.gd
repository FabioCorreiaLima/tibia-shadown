extends Node

signal player_data_loaded(data: Dictionary)
signal player_data_saved

const SAVE_FILE_PATH := "user://game.save"

var player_data: Dictionary = _default_player_data()


func _ready() -> void:
	load_player_data()


func _default_player_data() -> Dictionary:
	return {
		"player": {
			"meta_upgrade_currency": 0,
			"meta_upgrades": {},
			"current_class": "knight",
			"classes": {
				"knight": {
					"level": 1,
					"xp": 0,
					"unlocked": true,
					"unlocked_spells": [],
					"spent_talents": [],
				}
			},
			"stats": {
				"xp": 0,
				"level": 1,
				"max_health": 100.0,
				"current_health": 100.0,
				"max_mana": 50.0,
				"current_mana": 50.0,
				"defense": 0.0,
				"movement_speed": 80.0,
			},
			"login": {
				"remember_me": false,
				"last_email": "",
				"player_name": "",
			}
		}
	}


func _merge_defaults(target: Dictionary, defaults: Dictionary) -> void:
	for key in defaults:
		if not target.has(key):
			var val: Variant = defaults[key]
			target[key] = val.duplicate(true) if val is Dictionary or val is Array else val
		elif target[key] is Dictionary and defaults[key] is Dictionary:
			_merge_defaults(target[key], defaults[key])


func load_player_data() -> void:
	player_data = _default_player_data()
	if FileAccess.file_exists(SAVE_FILE_PATH):
		var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
		if file != null:
			var loaded: Variant = file.get_var()
			if loaded is Dictionary:
				_merge_defaults(loaded, _default_player_data())
				player_data = loaded
	player_data_loaded.emit(get_player_data())


func save_player_data() -> void:
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_var(player_data)
		player_data_saved.emit()


func get_player_data() -> Dictionary:
	return player_data.duplicate(true)


## Replaces the whole save with one that came from the server.  The local
## login preferences (remember me, last e-mail) stay as they are on this
## device.  emit_saved=false avoids sending the same data straight back.
func replace_player_data(data: Dictionary, emit_saved: bool = true) -> void:
	var incoming := data.duplicate(true)
	_merge_defaults(incoming, _default_player_data())
	if player_data.has("player") and player_data["player"].has("login"):
		incoming["player"]["login"] = player_data["player"]["login"].duplicate(true)
	player_data = incoming
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_var(player_data)
	player_data_loaded.emit(get_player_data())
	if emit_saved:
		player_data_saved.emit()


func ensure_class(class_id: String) -> void:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		classes[class_id] = {
			"level": 1,
			"xp": 0,
			"unlocked": class_id == "knight",
			"unlocked_spells": [],
			"spent_talents": [],
		}
		save_player_data()


func set_class_stat(class_id: String, key: String, value: Variant) -> void:
	ensure_class(class_id)
	player_data["player"]["classes"][class_id][key] = value
	save_player_data()


func get_class_stat(class_id: String, key: String, default: Variant = null) -> Variant:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		return default
	return classes[class_id].get(key, default)


func set_player_stat(key: String, value: Variant) -> void:
	player_data["player"]["stats"][key] = value
	save_player_data()


func get_player_stat(key: String, default: Variant = null) -> Variant:
	return player_data["player"]["stats"].get(key, default)


func save_login_data(remember_me: bool, email: String, player_name: String = "") -> void:
	player_data["player"]["login"]["remember_me"] = remember_me
	player_data["player"]["login"]["last_email"] = email
	if not player_name.is_empty():
		player_data["player"]["login"]["player_name"] = player_name
	save_player_data()


func get_remember_me() -> bool:
	return bool(player_data["player"]["login"].get("remember_me", false))


func get_last_email() -> String:
	return str(player_data["player"]["login"].get("last_email", ""))


func set_player_name(player_name: String) -> void:
	player_data["player"]["login"]["player_name"] = player_name
	save_player_data()


func get_player_name() -> String:
	return str(player_data["player"]["login"].get("player_name", ""))


func unlock_spell(class_id: String, spell_name: String) -> void:
	ensure_class(class_id)
	var unlocked: Array = player_data["player"]["classes"][class_id].get("unlocked_spells", [])
	if not unlocked.has(spell_name):
		unlocked.append(spell_name)
		player_data["player"]["classes"][class_id]["unlocked_spells"] = unlocked
		save_player_data()


func is_spell_unlocked(class_id: String, spell_name: String) -> bool:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		return false
	var unlocked: Variant = classes[class_id].get("unlocked_spells", [])
	return unlocked is Array and unlocked.has(spell_name)


func get_unlocked_spells(class_id: String) -> Array:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		return []
	var unlocked: Variant = classes[class_id].get("unlocked_spells", [])
	return unlocked.duplicate() if unlocked is Array else []


func spend_talent(class_id: String, talent_id: String) -> void:
	ensure_class(class_id)
	var spent: Array = player_data["player"]["classes"][class_id].get("spent_talents", [])
	if not spent.has(talent_id):
		spent.append(talent_id)
		player_data["player"]["classes"][class_id]["spent_talents"] = spent
		save_player_data()


func is_talent_spent(class_id: String, talent_id: String) -> bool:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		return false
	var spent: Variant = classes[class_id].get("spent_talents", [])
	return spent is Array and spent.has(talent_id)


func get_spent_talents(class_id: String) -> Array:
	var classes: Dictionary = player_data["player"]["classes"]
	if not classes.has(class_id):
		return []
	var spent: Variant = classes[class_id].get("spent_talents", [])
	return spent.duplicate() if spent is Array else []


func set_meta_upgrade_currency(amount: int) -> void:
	player_data["player"]["meta_upgrade_currency"] = amount
	save_player_data()


func get_meta_upgrade_currency() -> int:
	return int(player_data["player"].get("meta_upgrade_currency", 0))


func add_meta_upgrade_currency(amount: int) -> void:
	player_data["player"]["meta_upgrade_currency"] = get_meta_upgrade_currency() + amount
	save_player_data()


func get_meta_upgrades() -> Dictionary:
	return player_data["player"]["meta_upgrades"].duplicate(true)


func set_meta_upgrade(upgrade_id: String, data: Dictionary) -> void:
	player_data["player"]["meta_upgrades"][upgrade_id] = data
	save_player_data()


func set_current_class(class_id: String) -> void:
	player_data["player"]["current_class"] = class_id
	save_player_data()


func get_current_class() -> String:
	return str(player_data["player"].get("current_class", "knight"))


func get_inventory() -> Dictionary:
	var inventory: Variant = player_data["player"].get("inventory", {})
	return inventory.duplicate(true) if inventory is Dictionary else {}


func set_inventory(data: Dictionary) -> void:
	player_data["player"]["inventory"] = data.duplicate(true)
	save_player_data()
