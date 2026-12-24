extends Node
## What the player chose in the options, kept on this device: the volume of
## each kind of sound, the full screen and whether the town's data
## is hidden. Also turns the phone's Back button
## into the same "cancel" as Esc, so windows close instead of the whole game.

const PATH := "user://settings.cfg"
const BUSES: Array[StringName] = [&"SFX", &"MUSIC", &"AMBIENT"]

var _file := ConfigFile.new()
## A headless run (tests and tools) neither reads nor writes the player's file.
var _keeps_file := DisplayServer.get_name() != "headless"


func _ready() -> void:
	if not _keeps_file or _file.load(PATH) != OK:
		return
	for bus in BUSES:
		if _file.has_section_key("volume", bus):
			_apply_volume(bus, float(_file.get_value("volume", bus)))
	if _file.has_section_key("window", "fullscreen"):
		_apply_fullscreen(bool(_file.get_value("window", "fullscreen")))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for pressed: bool in [true, false]:
			var cancel := InputEventAction.new()
			cancel.action = &"ui_cancel"
			cancel.pressed = pressed
			Input.parse_input_event(cancel)


func has_bus(bus: StringName) -> bool:
	return AudioServer.get_bus_index(bus) >= 0


## From 0 (silent) to 1.
func volume(bus: StringName) -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)))


func set_volume(bus: StringName, share: float) -> void:
	_apply_volume(bus, share)
	_file.set_value("volume", bus, share)


func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	_apply_fullscreen(on)
	_file.set_value("window", "fullscreen", on)
	save()


## The data at the top of the town (TownDataToggle): shown until the player hides it.
func is_town_data_hidden() -> bool:
	return bool(_file.get_value("town", "data_hidden", false))


func set_town_data_hidden(on: bool) -> void:
	_file.set_value("town", "data_hidden", on)
	save()


## Called when the options close: a slider moves through many values.
func save() -> void:
	if _keeps_file and _file.save(PATH) != OK:
		push_warning("GameSettings: cannot write %s" % PATH)


func _apply_volume(bus: StringName, share: float) -> void:
	if has_bus(bus):
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(clampf(share, 0.0, 1.0)))


func _apply_fullscreen(on: bool) -> void:
	if on == is_fullscreen():
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
