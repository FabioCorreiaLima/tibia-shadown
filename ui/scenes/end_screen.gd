extends CanvasLayer
## The end of a hunt: how it went and the loot, as the server recorded it.

const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")
const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const TOWN_SCENE := "res://world/town/hub_world.tscn"
## How long the online world may take to record the hunt.
const RECORD_SECONDS := 12.0
## Tries over HTTP, and the wait between them, when the online world did not record it.
const TRIES := 3
const RETRY_SECONDS := 2.0

var _defeated := false
var _recorded := false
## True once the online world said it could not record the hunt.
var _refused := false
## The loot, or how the recording of the hunt is going.
var _loot_box: VBoxContainer

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	get_tree().paused = true
	LegacyMenuLayout.install(self, %PanelContainer, false, 260.0, 470.0).open()
	continue_button.pressed.connect(ScreenTransition.transition_to_scene.bind(TOWN_SCENE, true))
	# Leaving now would stop the tries to record the hunt.
	continue_button.disabled = true
	_loot_box = VBoxContainer.new()
	_loot_box.name = "LootBox"
	_loot_box.add_theme_constant_override("separation", 4)
	description_label.add_sibling(_loot_box)
	# set_defeat() runs right after this node enters the tree, so report on the next frame.
	_record_run.call_deferred()


func set_defeat() -> void:
	_defeated = true
	title_label.text = "Derrota"
	description_label.text = "Você perdeu!"
	play_jingle(true)


func play_jingle(defeat: bool = false) -> void:
	($DefeatStreamPlayer if defeat else $VictoryStreamPlayer).play()


func _record_run() -> void:
	await _report_run()
	continue_button.disabled = false
	continue_button.grab_focus()


## Sends the result of this hunt to the server.
func _report_run() -> void:
	var scene := get_tree().current_scene
	var stage_id := StageRegistry.id_of_scene(scene.scene_file_path) if scene != null else ""
	if stage_id.is_empty():
		return
	_say("Registrando a caçada...")
	var cleared := not _defeated
	# Online, the server measures the run itself; this only says how it ended.
	if NetworkManager.report_stage_result(cleared, GameEvents.stage_kills):
		NetworkManager.stage_recorded.connect(_on_stage_recorded, CONNECT_ONE_SHOT)
		NetworkManager.server_error.connect(_on_server_error, CONNECT_ONE_SHOT)
		var deadline := Time.get_ticks_msec() + int(RECORD_SECONDS * 1000.0)
		while not _recorded and not _refused and NetworkManager.is_online() and Time.get_ticks_msec() < deadline:
			await get_tree().create_timer(0.2).timeout
		if _recorded:
			return
	await _report_over_http(stage_id, cleared)


## The online world did not record the hunt: send the same run, opened with the
## stage, over HTTP. The server pays it once, whichever way it arrives.
func _report_over_http(stage_id: String, cleared: bool) -> void:
	var result: Dictionary = {}
	for attempt in TRIES:
		if attempt > 0:
			await get_tree().create_timer(RETRY_SECONDS).timeout
		result = await ApiClient.report_stage_run(stage_id, cleared, GameEvents.stage_kills)
		# The answer of the online world may still arrive while this waits.
		if _recorded:
			return
		if result.ok or (int(result.status) > 0 and int(result.status) < 500):
			break
	if result.ok and result.data is Dictionary:
		_on_stage_recorded(result.data)
	elif str(result.code) == "RUN_NOT_OPEN":
		_say("O servidor já encerrou esta caçada. Confira a mochila na cidade.")
	else:
		_say("A caçada não foi registrada. %s" % str(result.error))


func _on_server_error(_message: String) -> void:
	_refused = true


func _on_stage_recorded(result: Dictionary) -> void:
	_recorded = true
	var loot: Variant = result.get("loot", [])
	_show_server_loot(loot if loot is Array else [], int(result.get("lootLost", 0)))
	for line in GearNews.lines(result.get("gear")):
		_loot_box.add_child(PixelUI.make_label(line, 15, PixelUI.GOLD, true))


## The loot the server put in the bag: [{id, qty}, ...], equipment first.
func _show_server_loot(loot: Array, lost: int) -> void:
	PixelUI.clear(_loot_box)
	var items := loot.filter(func(entry: Variant) -> bool: return entry is Dictionary and ItemDatabase.has(str(entry.get("id", ""))))
	if items.is_empty():
		_say("Sem espólio: a mochila está cheia." if lost > 0 else "Nenhum item caiu desta vez.")
		return
	_loot_box.add_child(PixelUI.make_label("Espólio guardado na mochila", 15, PixelUI.GOLD, true))
	var materials := items.filter(_is_material)
	for entry: Dictionary in items.filter(func(entry: Dictionary) -> bool: return not _is_material(entry)) + materials:
		var item_id := str(entry["id"])
		var quality: Dictionary = ItemDatabase.quality_of(entry)
		var card: Array[Control] = []
		card.append(ItemCard.listing(item_id, int(entry.get("qty", 1)), "", false, func() -> void: ItemInfo.toggle(card[0], item_id, "", quality), quality))
		_loot_box.add_child(card[0])
	if lost > 0:
		var text := "1 item ficou para trás: a mochila encheu." if lost == 1 else "%d itens ficaram para trás: a mochila encheu." % lost
		_loot_box.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))


static func _is_material(entry: Dictionary) -> bool:
	return str(ItemDatabase.get_item(str(entry["id"])).get("type", "")) == "material"


func _say(text: String) -> void:
	PixelUI.clear(_loot_box)
	_loot_box.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))
