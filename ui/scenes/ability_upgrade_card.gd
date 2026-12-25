extends TapCard
## One of the powers to choose from: name, picture, text and stars.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const StarRow = preload("res://ui/scenes/spell_star_row.gd")

const SUPREME_BACK := Color("#3A2A10")

## Picked: the other cards are out from now on.
signal picked
## The picked card finished its animation.
signal selected

@onready var name_label: Label = $%NameLabel
@onready var description_label: Label = $%DescriptionLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hover_animation_player: AnimationPlayer = $HoverAnimationPlayer

var disabled := false

func _ready() -> void:
	tapped.connect(select_card)
	mouse_entered.connect(on_mouse_entered)
	# Plain name on top (no box) and the text in a darker box, as on the
	# power-up cards of the reference.
	(name_label.get_parent() as PanelContainer).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var text_box := PanelContainer.new()
	text_box.name = "TextBox"
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.32)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(4)
	text_box.add_theme_stylebox_override("panel", style)
	var box := description_label.get_parent()
	var at := description_label.get_index()
	box.remove_child(description_label)
	text_box.add_child(description_label)
	box.add_child(text_box)
	box.move_child(text_box, at)

func play_in(delay: float = 0) -> void:
	modulate = Color.TRANSPARENT
	await get_tree().create_timer(delay).timeout
	modulate = Color.WHITE
	animation_player.play('in')

func play_discard() -> void:
	disabled = true
	animation_player.play('discard')

func select_card() -> void:
	if disabled:
		return
	disabled = true
	picked.emit()
	animation_player.play('selected')
	for other_card in get_tree().get_nodes_in_group('upgrade_card'):
		if other_card != self:
			other_card.play_discard()
	await animation_player.animation_finished
	selected.emit()

func set_ability_upgrade(upgrade: AbilityUpgrade) -> void:
	name_label.text = upgrade.name
	description_label.text = upgrade.description
	_show_icon(upgrade.icon)
	_show_stars(upgrade)
	if upgrade is SpellUpgrade and (upgrade as SpellUpgrade).kind == SpellUpgrade.Kind.EVOLVE:
		_show_supreme()


## Star flow of a spell with stars, under the name: had, new and to come.
func _show_stars(upgrade: AbilityUpgrade) -> void:
	var most := int(upgrade.get("stars_max")) if upgrade.get("stars_max") != null else 0
	if most <= 0:
		return
	var row := StarRow.new()
	row.name = "Stars"
	row.setup(int(upgrade.get("stars_now")), int(upgrade.get("stars_next")), most)
	var box: VBoxContainer = $MarginContainer/VBoxContainer
	box.add_child(row)


## A golden frame and name, so the supreme card stands out from the others.
func _show_supreme() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = SUPREME_BACK
	frame.border_color = PixelUI.GOLD
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", frame)
	name_label.add_theme_color_override("font_color", PixelUI.GOLD)


func _show_icon(texture: Texture2D) -> void:
	var box: VBoxContainer = $MarginContainer/VBoxContainer
	var old := box.get_node_or_null("Icon")
	if old != null:
		old.queue_free()
	if texture == null:
		return
	var icon: TextureRect = PixelUI.make_icon(texture, 44)
	icon.name = "Icon"
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	box.move_child(icon, 1)

func on_mouse_entered() -> void:
	if disabled: return
	hover_animation_player.play('hover')
