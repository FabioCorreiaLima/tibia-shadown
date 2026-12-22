class_name UpdateNotice
extends Button
## "Há uma versão nova": shows only when the site has a newer game than the one
## running. The page of the web build does the checking (tools/web/cache_bust.py);
## elsewhere this never shows. It belongs on screens where the player loses
## nothing by starting again: the login and the town, never a stage.

const TEXT := "  Versão nova! Toque para atualizar  "
const ASK_EVERY_SECONDS := 5.0


func _init() -> void:
	name = "UpdateNotice"
	text = TEXT
	visible = false
	custom_minimum_size = Vector2(0, 44)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(self, "gold", 16)
	pressed.connect(_update)


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = ASK_EVERY_SECONDS
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()


func _refresh() -> void:
	visible = _has_new_version()


## Sends what is not on the server yet and opens the new game.
func _update() -> void:
	disabled = true
	text = "  Atualizando...  "
	if ApiClient.has_active_player() and ApiClient.save_synced:
		var sent: Dictionary = await ApiClient.push_state_now()
		if not is_inside_tree():
			return
		# No answer (the town already says so): stay, or the progress is lost.
		var status := int(sent.get("status", 0))
		if status == 0 or status >= 500:
			disabled = false
			text = TEXT
			return
	_open_new_version()


## The page only exists in the browser; tests answer in its place.
func _has_new_version() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("Boolean(window.gameUpdate && window.gameUpdate.ready)"))


func _open_new_version() -> void:
	JavaScriptBridge.eval("window.gameUpdate.open()")
