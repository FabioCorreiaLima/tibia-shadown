extends CanvasLayer
## The spell choice when the stage bar fills: a framed window with the spells
## already learned (slots on top), three cards side by side and a button to
## draw other choices, a few times per stage.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const CARD_WIDTH := 116.0
const SLOT_SIZE := 26.0

signal upgrade_selected(upgrade: AbilityUpgrade)

@export var upgrade_card_scene: PackedScene
@onready var card_container: Container = %CardContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _box: VBoxContainer
var _slots: HBoxContainer
var _reroll_button: Button
var _reroll: Callable
var _choosing := false


func _ready() -> void:
	get_tree().paused = true
	_frame_cards()


## Puts the cards in a framed window with a title, three side by side.
func _frame_cards() -> void:
	var margin: MarginContainer = $MarginContainer
	var center := CenterContainer.new()
	margin.add_child(center)
	var panel := PixelUI.make_panel()
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	panel.add_child(_box)
	_box.add_child(PixelUI.make_label("Escolha um poder", 20, PixelUI.GOLD, true))
	card_container.reparent(_box, false)
	var gap := float(card_container.get_theme_constant("h_separation"))
	card_container.custom_minimum_size.x = CARD_WIDTH * 3.0 + gap * 2.0


## The spells already learned in this stage, one slot each, and the free
## slots still to fill: the attacks on the left, the support on the right.
func set_spell_slots(book: StageSpellBook) -> void:
	if _slots != null:
		_slots.queue_free()
	_slots = HBoxContainer.new()
	_slots.name = "SpellSlots"
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots.add_theme_constant_override("separation", 14)
	_slots.add_child(_make_slots("Ataque", book, false))
	_slots.add_child(VSeparator.new())
	_slots.add_child(_make_slots("Suporte", book, true))
	_box.add_child(_slots)
	_box.move_child(_slots, 1)


func _make_slots(title: String, book: StageSpellBook, support: bool) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.name = title
	block.add_theme_constant_override("separation", 4)
	block.add_child(PixelUI.make_label(title, 13, PixelUI.MUTED_TEXT, true))
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	block.add_child(row)
	var learned := book.learned_spells(support)
	for i in book.slot_count(support):
		row.add_child(_make_slot(learned[i] if i < learned.size() else null))
	return block


func _make_slot(spell: SpellData) -> Control:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.border_color = PixelUI.GOLD_LINE if spell != null else Color(0.45, 0.38, 0.28, 0.6)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(2)
	slot.add_theme_stylebox_override("panel", style)
	if spell != null and spell.icon != null:
		var icon := PixelUI.make_icon(spell.icon, SLOT_SIZE - 4.0)
		slot.add_child(icon)
		slot.tooltip_text = spell.display_name if not spell.display_name.is_empty() else spell.spell_name.capitalize()
	return slot


## Shows the "draw again" button; `reroll` gives three new choices.
func set_reroll(left: int, reroll: Callable) -> void:
	_reroll = reroll
	if _reroll_button == null:
		_reroll_button = PixelUI.make_button("", Vector2(0, 40))
		_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_reroll_button.custom_minimum_size.x = 190.0
		_reroll_button.pressed.connect(_on_reroll_pressed)
		_box.add_child(_reroll_button)
	_reroll_button.text = "Sortear de novo (%d)" % left
	_reroll_button.disabled = left <= 0


func _on_reroll_pressed() -> void:
	if _choosing or not _reroll.is_valid():
		return
	_reroll.call()


func set_ability_upgrades(upgrades: Array[AbilityUpgrade]) -> void:
	PixelUI.clear(card_container)
	var delay := 0.0
	for upgrade in upgrades:
		var card_instance := upgrade_card_scene.instantiate()
		card_container.add_child(card_instance)
		card_instance.set_ability_upgrade(upgrade)
		card_instance.play_in(delay)
		if delay == 0.0:
			card_instance.grab_focus(true)
		card_instance.picked.connect(_lock)
		card_instance.selected.connect(on_upgrade_selected.bind(upgrade))
		delay += 0.2


## A choice was made: no other card and no new draw while it plays.
func _lock() -> void:
	_choosing = true
	if _reroll_button != null:
		_reroll_button.disabled = true


func on_upgrade_selected(upgrade: AbilityUpgrade) -> void:
	upgrade_selected.emit(upgrade)
	animation_player.play('out')
	await animation_player.animation_finished
	get_tree().paused = false
	queue_free()
