class_name ConfirmDialog
extends CanvasLayer
## Asks before something that can't be undone. Closing it is a "no".

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LAYER := 30


## Opens over `host` and calls `on_confirm` only when the player says yes.
static func ask(host: Node, title: String, question: String, yes_text: String, on_confirm: Callable) -> ConfirmDialog:
	var dialog := ConfirmDialog.new()
	dialog.name = "ConfirmDialog"
	dialog.layer = LAYER
	host.add_child(dialog)
	var shell := ModalShell.build(dialog, title, dialog.queue_free, Vector2(420, 280))
	var body: VBoxContainer = shell["body"]
	var text := PixelUI.make_label(question, 15, PixelUI.LIGHT_TEXT, true)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(text)
	var yes := PixelUI.make_button(yes_text, Vector2(0, 46), true)
	yes.name = "ConfirmYes"
	yes.pressed.connect(func() -> void:
		dialog.queue_free()
		on_confirm.call()
	)
	body.add_child(yes)
	return dialog
