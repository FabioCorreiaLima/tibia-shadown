class_name UpdateNotice
extends Button
## "Há uma versão nova": shows only when there is a newer game than the one
## running. On the web the page does the checking (tools/web/cache_bust.py). The
## Android app compares its number with the published one, and the tap downloads
## the new app (tools/app/build_android.sh). Elsewhere this never shows. It
## belongs on screens where the player loses nothing by starting again: the login
## and the town, never a stage.

const TEXT := "  Versão nova! Toque para atualizar  "
const ASK_EVERY_SECONDS := 5.0
const APP_URL := "https://github.com/FabioCorreiaLima/tibia-shadown/releases/latest/download/"

## The number of the last app published; 0 until it is known.
static var _published_app := 0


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
	if OS.has_feature("android") and _published_app == 0:
		_ask_published_app()


func _refresh() -> void:
	visible = _has_new_version()


## Sends what is not on the server yet and opens the new game.
func _update() -> void:
	disabled = true
	text = "  Atualizando...  "
	if ApiClient.has_active_player() and ApiClient.character.save_synced:
		var sent: Dictionary = await ApiClient.character.push_save()
		if not is_inside_tree():
			return
		# No answer (the town already says so): stay, or the progress is lost.
		var status := int(sent.get("status", 0))
		if status == 0 or status >= 500:
			disabled = false
			text = TEXT
			return
	_open_new_version()


func _ask_published_app() -> void:
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(func(_result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		if status == 200:
			_published_app = body.get_string_from_utf8().strip_edges().to_int()
			_refresh()
		request.queue_free())
	if request.request(APP_URL + "version.txt") != OK:
		request.queue_free()


## The page only exists in the browser; tests answer in its place.
func _has_new_version() -> bool:
	if OS.has_feature("android"):
		return _is_newer(_published_app, str(ProjectSettings.get_setting("application/config/version", "")))
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("Boolean(window.gameUpdate && window.gameUpdate.ready)"))


func _open_new_version() -> void:
	if OS.has_feature("android"):
		OS.shell_open(APP_URL + "Shadown.apk")
		# The game stays open while the phone downloads the app.
		disabled = false
		text = TEXT
		return
	JavaScriptBridge.eval("window.gameUpdate.open()")


## An app without a number was built by hand, so there is nothing to compare.
static func _is_newer(published: int, running: String) -> bool:
	return running.is_valid_int() and published > running.to_int()
