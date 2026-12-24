class_name InstallButton
extends Button
## "Instalar no celular": keeps the web game on the phone's home screen, where it
## opens like an app. The page knows whether the phone can do it (tools/web/shell.html,
## window.gameInstall): on Android the browser asks the player; on an iPhone only
## the player can do it, so this says how. Hidden everywhere else.

signal told_how(text: String)

const TEXT := "  Instalar no celular  "
const BY_HAND := "No Safari, toque em Compartilhar e depois em \"Adicionar à Tela de Início\"."
const ASK_EVERY_SECONDS := 2.0


func _init() -> void:
	name = "InstallButton"
	text = TEXT
	visible = false
	custom_minimum_size = Vector2(0, 40)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(self, "gold", 14)
	pressed.connect(_install)


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = ASK_EVERY_SECONDS
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()


func _refresh() -> void:
	visible = not _way().is_empty()


func _install() -> void:
	if _way() == "by_hand":
		told_how.emit(BY_HAND)
	else:
		_ask()
		visible = false


## "ask", "by_hand" or nothing. The page only exists in the browser; tests answer
## in its place.
func _way() -> String:
	return str(JavaScriptBridge.eval("window.gameInstall ? window.gameInstall.way : ''")) if OS.has_feature("web") else ""


func _ask() -> void:
	JavaScriptBridge.eval("window.gameInstall.ask()")
