extends CanvasLayer

const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")
const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _loot_shown := false
var _defeated := false

@onready var panel_container: PanelContainer = %PanelContainer
@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var victory_stream_player: AudioStreamPlayer = $VictoryStreamPlayer
@onready var defeat_stream_player: AudioStreamPlayer = $DefeatStreamPlayer
@onready var continue_button: Button = %ContinueButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	LegacyMenuLayout.install(self, panel_container, false, 260.0, 470.0)
	panel_container.resized.connect(_center_pivot)
	_center_pivot()
	var tween = create_tween()
	tween.tween_property(
		panel_container, 'scale', Vector2.ZERO, 0
	)
	tween.tween_property(
		panel_container, 'scale', Vector2.ONE, .3
	).set_ease(
		Tween.EASE_OUT
	).set_trans(
		Tween.TRANS_BACK
	)
	
	get_tree().paused = true
	continue_button.pressed.connect(on_continue_button_pressed)
	quit_button.pressed.connect(on_quit_button_pressed)
	# set_defeat() runs right after this node enters the tree, so report on the next frame.
	call_deferred("_report_run")

func set_defeat() -> void:
	_defeated = true
	title_label.text = "Derrota"
	description_label.text = "Você perdeu!"
	play_jingle(true)

func play_jingle(defeat: bool = false):
	if defeat: defeat_stream_player.play()
	else:
		victory_stream_player.play()
		_show_loot()


## Victory loot without an account: a couple of random items go to the bag and
## show as item cards. With an account the server rolls the loot when the run is
## recorded, and `_show_server_loot` shows it.
func _show_loot() -> void:
	if _loot_shown or ApiClient.has_active_player():
		return
	_loot_shown = true
	var inventory := get_node_or_null("/root/PlayerInventory")
	if inventory == null:
		return
	var loot: Array = inventory.grant_hunt_loot(2)
	var materials: Array = inventory.grant_stage_materials(_current_stage_id())
	_loot_box(loot, materials)


## The loot the server put in the bag: [{id, qty}, ...].
func _show_server_loot(loot: Variant) -> void:
	if _loot_shown or _defeated or not is_inside_tree():
		return
	_loot_shown = true
	var items: Array = []
	var materials: Array = []
	if loot is Array:
		for entry in loot:
			if entry is Dictionary and ItemDatabase.has(str(entry.get("id", ""))):
				var key := str(entry.get("id", ""))
				if str(ItemDatabase.get_item(key).get("type", "")) == "material":
					materials.append([key, int(entry.get("qty", 1))])
				else:
					items.append(key)
	_loot_box(items, materials)


func _loot_box(loot: Array, materials: Array) -> void:
	var box := VBoxContainer.new()
	box.name = "LootBox"
	box.add_theme_constant_override("separation", 4)
	description_label.get_parent().add_child(box)
	description_label.get_parent().move_child(box, description_label.get_index() + 1)
	if loot.is_empty() and materials.is_empty():
		box.add_child(PixelUI.make_label("Sem espólio: a mochila está cheia.", 14, PixelUI.MUTED_TEXT, true))
		return
	box.add_child(PixelUI.make_label("Espólio guardado na mochila", 15, PixelUI.GOLD, true))
	for item_id in loot:
		box.add_child(ItemCard.listing(str(item_id), 1, "", false, Callable()))
	for entry in materials:
		box.add_child(ItemCard.listing(str(entry[0]), int(entry[1]), "", false, Callable()))

## The only button after a hunt: the upgrades screen became talents, so it
## goes straight back to town. The old "Menu principal" button is hidden and
## goes to the same place.
func on_continue_button_pressed():
	ScreenTransition.transition_to_scene('res://world/town/hub_world.tscn', true)

func on_quit_button_pressed():
	ScreenTransition.transition_to_scene('res://world/town/hub_world.tscn', true)


func _center_pivot() -> void:
	panel_container.pivot_offset = panel_container.size / 2


## Sends the result of this hunt to the server when the player is online.
func _report_run() -> void:
	if not ApiClient.has_active_player():
		return
	var stage_id := _current_stage_id()
	if stage_id.is_empty():
		return
	var cleared := not _defeated
	# Online, the server measures the run itself; this only says how it ended.
	if not NetworkManager.stage_recorded.is_connected(_on_stage_recorded):
		NetworkManager.stage_recorded.connect(_on_stage_recorded, CONNECT_ONE_SHOT)
	if NetworkManager.report_stage_result(cleared, GameEvents.stage_kills):
		return
	NetworkManager.stage_recorded.disconnect(_on_stage_recorded)
	# Solo, the server timed the run from when the stage opened.
	var result: Dictionary = await ApiClient.report_stage_run(stage_id, cleared, GameEvents.stage_kills)
	if result.get("ok", false) and result.data is Dictionary:
		_show_server_loot(result.data.get("loot", []))


func _on_stage_recorded(result: Dictionary) -> void:
	_show_server_loot(result.get("loot", []))


func _current_stage_id() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	for stage in StageRegistry.all():
		if str(stage.get("scene", "")) == scene.scene_file_path:
			return str(stage.get("id", ""))
	return ""
