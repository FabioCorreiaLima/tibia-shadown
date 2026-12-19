extends PanelContainer

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const StarRow = preload("res://ui/scenes/spell_star_row.gd")

signal selected

@onready var name_label: Label = $%NameLabel
@onready var description_label: Label = $%DescriptionLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hover_animation_player: AnimationPlayer = $HoverAnimationPlayer

var disabled = false

func _ready() -> void:
	gui_input.connect(on_gui_input)
	mouse_entered.connect(on_mouse_entered)

func play_in(delay: float = 0) -> void:
	modulate = Color.TRANSPARENT
	await get_tree().create_timer(delay).timeout
	modulate = Color.WHITE
	animation_player.play('in')

func play_discard() -> void:
	animation_player.play('discard')

func select_card() -> void:
	disabled = true
	animation_player.play('selected')
	for other_card in get_tree().get_nodes_in_group('upgrade_card'):
		if other_card == self:
			continue
		other_card.play_discard()
		
	await animation_player.animation_finished
	selected.emit()

func set_ability_upgrade(upgrade: AbilityUpgrade):
	name_label.text = upgrade.name
	description_label.text = upgrade.description
	_show_icon(upgrade.icon)
	_show_stars(upgrade)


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
	box.move_child(row, description_label.get_index())


func _show_icon(texture: Texture2D) -> void:
	var box: VBoxContainer = $MarginContainer/VBoxContainer
	var old := box.get_node_or_null("Icon")
	if old != null:
		old.queue_free()
	if texture == null:
		return
	var icon: TextureRect = PixelUI.make_icon(texture, 28)
	box.add_child(icon)
	box.move_child(icon, 0)

func on_gui_input(event: InputEvent):
	if disabled: return
	if event.is_action_pressed("left_click"): select_card()

func on_mouse_entered():
	if disabled: return
	hover_animation_player.play('hover')
