extends Node
## The copy of the character's save kept on this device, plus the login
## preferences. The server holds the real one: ApiClient sends every change
## there and swaps this copy when a character enters the game.

## The save changed here and has to reach the server.
signal saved

const SAVE_FILE_PATH := "user://game.save"

var _data: Dictionary = _default_data()
var _write_queued := false


func _ready() -> void:
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	var loaded: Variant = file.get_var() if file != null else null
	if loaded is Dictionary:
		_fill_missing(loaded, _default_data())
		_data = loaded


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and _write_queued:
		_write()


## Writes the file at the end of the frame, once for all the changes in it.
func save() -> void:
	if _write_queued:
		return
	_write_queued = true
	_save_now.call_deferred()


func get_player_data() -> Dictionary:
	return _data.duplicate(true)


## Swaps the whole save for the one from the server. The login preferences
## (remember me, last e-mail) stay as they are on this device.
func replace_player_data(data: Dictionary) -> void:
	var incoming := data.duplicate(true)
	_fill_missing(incoming, _default_data())
	incoming["player"]["login"] = _login().duplicate(true)
	_data = incoming
	_write()


# --- Vocations ---------------------------------------------------------------

func ensure_class(class_id: String) -> void:
	if not _classes().has(class_id):
		_classes()[class_id] = _new_class(class_id == "knight")
		save()


func set_class_stat(class_id: String, key: String, value: Variant) -> void:
	ensure_class(class_id)
	_classes()[class_id][key] = value
	save()


func get_class_stat(class_id: String, key: String, default: Variant = null) -> Variant:
	var progress: Dictionary = _classes().get(class_id, {})
	return progress.get(key, default)


func set_current_class(class_id: String) -> void:
	_data["player"]["current_class"] = class_id
	save()


func get_current_class() -> String:
	return str(_data["player"].get("current_class", "knight"))


# --- Attributes --------------------------------------------------------------

func set_player_stat(key: String, value: Variant) -> void:
	_data["player"]["stats"][key] = value
	save()


func get_player_stat(key: String, default: Variant = null) -> Variant:
	return _data["player"]["stats"].get(key, default)


# --- Login -------------------------------------------------------------------

func set_remember_me(value: bool) -> void:
	_login()["remember_me"] = value
	save()


func get_remember_me() -> bool:
	return bool(_login().get("remember_me", false))


func set_last_email(email: String) -> void:
	_login()["last_email"] = email
	save()


func get_last_email() -> String:
	return str(_login().get("last_email", ""))


func set_player_name(player_name: String) -> void:
	_login()["player_name"] = player_name
	save()


func get_player_name() -> String:
	return str(_login().get("player_name", ""))


# -----------------------------------------------------------------------------

func _classes() -> Dictionary:
	return _data["player"]["classes"]


func _login() -> Dictionary:
	return _data["player"]["login"]


func _save_now() -> void:
	_write()
	saved.emit()


func _write() -> void:
	_write_queued = false
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Não foi possível gravar o save neste aparelho.")
		return
	file.store_var(_data)


func _new_class(unlocked: bool) -> Dictionary:
	return {"level": 1, "xp": 0, "unlocked": unlocked, "unlocked_spells": [], "spent_talents": []}


func _default_data() -> Dictionary:
	return {
		"player": {
			"current_class": "knight",
			"classes": {"knight": _new_class(true)},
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
			"login": {"remember_me": false, "last_email": "", "player_name": ""},
		}
	}


func _fill_missing(target: Dictionary, defaults: Dictionary) -> void:
	for key: String in defaults:
		if not target.has(key):
			target[key] = defaults[key]
		elif target[key] is Dictionary and defaults[key] is Dictionary:
			_fill_missing(target[key], defaults[key])
