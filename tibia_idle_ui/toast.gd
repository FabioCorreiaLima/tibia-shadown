class_name Toast
extends Control
## Notificação discreta perto da barra inferior. Uma por vez: a nova substitui a atual.

var _panel: Panel
var _label: Label
var _tween: Tween


func _ready() -> void:
	position = Vector2(120, 2040)
	size = Vector2(840, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_panel = UI.panel(self, Rect2(Vector2.ZERO, size), UI.C_DARK_PANEL, 24, 4, UI.C_FRAME)
	_label = UI.label(self, "", Rect2(Vector2(30, 0), Vector2(780, 110)), 36, UI.C_WHITE,
		HORIZONTAL_ALIGNMENT_CENTER)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Bus.toast.connect(show_text)


func show_text(text: String, kind: String = "info") -> void:
	_label.text = text
	var bg := UI.C_DARK_PANEL
	if kind == "success":
		bg = Color(0.12, 0.32, 0.16, 0.95)
	elif kind == "error":
		bg = Color(0.45, 0.14, 0.16, 0.95)
	_panel.add_theme_stylebox_override("panel", UI.box(bg, 24, 4, UI.C_FRAME))

	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_tween.tween_interval(1.8)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
