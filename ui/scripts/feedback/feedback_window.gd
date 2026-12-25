class_name FeedbackWindow
extends CanvasLayer
## "Enviar feedback": the player picks what it is about and writes it. The
## server keeps it with the account's e-mail (tibia-back-end, feedback).

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const KINDS := [["suggestion", "Sugestão"], ["bug", "Problema"], ["praise", "Elogio"]]
## The same limits as the server (FEEDBACK_RULES).
const SHORTEST := 5
const LONGEST := 1000
const LAYER := 10

var _kind := "suggestion"
var _text: TextEdit
var _count: Label
var _send_button: Button


## Opens above `screen`, the window whose button was tapped, or over the town.
static func open(screen: Node) -> FeedbackWindow:
	var window := FeedbackWindow.new()
	window.layer = (screen as CanvasLayer).layer + 1 if screen is CanvasLayer else LAYER
	screen.add_child(window)
	return window


func _ready() -> void:
	name = "FeedbackWindow"
	var body: VBoxContainer = ModalShell.build(
		self, "Enviar feedback", queue_free, Vector2(520, 560), "Conte o que achou, o que falta ou o que deu errado.")["body"]
	body.add_child(PixelUI.make_tabs(KINDS, _kind, "Kind", func(picked: String) -> void: _kind = picked))
	_text = TextEdit.new()
	_text.name = "FeedbackText"
	_text.placeholder_text = "Escreva aqui"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("font_size", 16)
	_text.text_changed.connect(_refresh)
	body.add_child(_text)
	_count = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	body.add_child(_count)
	_send_button = PixelUI.make_button("Enviar", Vector2(0, 48), true)
	_send_button.name = "SendFeedbackButton"
	_send_button.pressed.connect(_send)
	body.add_child(_send_button)
	_refresh()


func _message() -> String:
	return _text.text.strip_edges()


func _refresh() -> void:
	var length := _message().length()
	_count.text = "%d de %d letras" % [length, LONGEST]
	_count.modulate = PixelUI.ERROR_TEXT if length > LONGEST else Color.WHITE
	_send_button.disabled = length < SHORTEST or length > LONGEST


func _send() -> void:
	_send_button.disabled = true
	var result: Dictionary = await ApiClient.feedback.send(_kind, _message())
	# Closed while it was on its way: there is nobody left to tell.
	if not is_inside_tree():
		return
	if result.get("ok", false):
		Toasts.say(self, "Recebido! Obrigado por ajudar a melhorar o jogo.", PixelUI.GOLD)
		queue_free()
	else:
		# What was written stays, to try again.
		Toasts.say(self, str(result.get("error", ErrorText.GENERIC)), PixelUI.ERROR_TEXT)
		_refresh()
