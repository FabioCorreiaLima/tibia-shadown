class_name WorldUI
## Small helpers for the town's dialogs (NPC talk, bank, portal, online).

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")


## Opens a modal shell on a new CanvasLayer added to `host`. Returns the shell
## dictionary plus "layer". Closing frees the layer.
static func open_modal(host: Node, title: String, subtitle: String = "", max_size: Vector2 = Vector2(520, 640)) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 6
	layer.name = "Modal_" + title.validate_node_name()
	host.add_child(layer)
	var close := func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
	var shell := PixelUI.create_modal_shell(layer, title, close, max_size, subtitle)
	shell["layer"] = layer
	shell["close"] = close
	return shell


static func card(text: String, color: Color = PixelUI.LIGHT_TEXT, size: int = 15) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	panel.add_child(PixelUI.make_label(text, size, color, false))
	return panel
