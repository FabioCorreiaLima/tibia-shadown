class_name CreateCharacterPanel
extends Control
## The panel over the character list that creates another character.

## The server created it; `player_id` is the new character's.
signal created(player_id: int)
## A line for the player to read.
signal message(text: String, color: Color)

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const CharacterForm = preload("res://ui/scripts/character_form.gd")
## What to say for each error status of the server (0 = no answer).
const ERRORS := {
	0: "Não foi possível falar com o servidor.",
	409: "Esse nome de personagem já está em uso.",
}

var form: CharacterForm
var _cancel: Button
var _confirm: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var window := get_viewport_rect().size
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size = window
	scroll.add_child(center)

	var panel := PixelUI.make_panel(PixelUI.PEACH, Vector2(clampf(window.x - 28.0, 260.0, 440.0), 0), PixelUI.INK)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(PixelUI.make_label("Novo personagem", 22, PixelUI.GOLD, true))
	form = CharacterForm.new()
	box.add_child(form)
	box.add_child(_build_buttons())
	form.load_worlds()


func _build_buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_cancel = PixelUI.make_button("Cancelar", Vector2(0, 46))
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel.pressed.connect(queue_free)
	row.add_child(_cancel)
	_confirm = PixelUI.make_button("Criar", Vector2(0, 46), true)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.pressed.connect(submit)
	row.add_child(_confirm)
	return row


func submit() -> void:
	var problem: String = form.problem()
	if not problem.is_empty():
		message.emit(problem, PixelUI.TERRACOTTA)
		return
	# No leaving halfway: the list wouldn't learn about the new character.
	_confirm.disabled = true
	_cancel.disabled = true
	var result: Dictionary = await ApiClient.create_player(form.character_name(), form.selected_class, form.server_id())
	_confirm.disabled = false
	_cancel.disabled = false
	if not result.get("ok", false):
		message.emit(ERRORS.get(int(result.get("status", 0)), str(result.get("error", ""))), PixelUI.TERRACOTTA)
		return
	message.emit("Personagem criado!", PixelUI.GREEN)
	created.emit(int(result.data.get("id", 0)))
	queue_free()
