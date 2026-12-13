class_name ConfirmDialog
extends Control
## Caixa de confirmação para ações que não dá para desfazer.

var _on_yes: Callable


func setup(text: String, on_yes: Callable) -> void:
	_on_yes = on_yes
	position = Vector2.ZERO
	size = Vector2(UI.W, UI.H)

	# Véu que bloqueia o toque no que está por baixo
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	UI.panel(self, Rect2(140, 960, 800, 480), UI.C_FRAME, 36)
	UI.panel(self, Rect2(160, 980, 760, 440), UI.C_PEACH, 26)
	UI.label(self, "Confirmar", Rect2(160, 1000, 760, 80), 56, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var body := UI.label(self, text, Rect2(190, 1090, 700, 160), 40, UI.C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.button(self, "Cancelar", Rect2(190, 1270, 300, 110), 42, UI.C_NAV, UI.C_WHITE, _cancel)
	UI.button(self, "Confirmar", Rect2(510, 1270, 300, 110), 42, UI.C_RED, UI.C_WHITE, _confirm)


func _confirm() -> void:
	_on_yes.call()
	queue_free()


func _cancel() -> void:
	queue_free()
