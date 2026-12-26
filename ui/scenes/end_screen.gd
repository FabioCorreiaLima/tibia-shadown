extends CanvasLayer
## The end of a hunt: its time and kills, what the server paid for it and, behind
## a button, the statistics.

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
## How many fell of each monster, for the bestiary.
var _fallen: Dictionary = {}
var _facts := HFlowContainer.new()
## The gains, or how the recording of the hunt is going.
var _gains := HuntGains.new()

@onready var title_label: Label = %TitleLabel
@onready var description_label: Label = %DescriptionLabel
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	get_tree().paused = true
	LegacyMenuLayout.install(self, %PanelContainer, false, 260.0, 470.0).open()
	continue_button.pressed.connect(ScreenTransition.transition_to_scene.bind(TOWN_SCENE, true))
	# Leaving now would stop the tries to record the hunt.
	continue_button.disabled = true
	description_label.text = StageRegistry.title_of(_stage_id())
	_facts.name = "Facts"
	_facts.alignment = FlowContainer.ALIGNMENT_CENTER
	_facts.add_theme_constant_override("h_separation", 18)
	description_label.add_sibling(_facts)
	_facts.add_sibling(_gains)
	HuntStatisticsWindow.add_button(self, continue_button.get_parent(), 0)
	var statistics := HuntStatistics.of_stage(get_tree())
	if statistics != null:
		_fallen = statistics.fallen
	_show_facts(int(statistics.seconds) if statistics != null else 0, GameEvents.stage_kills)
	# set_defeat() runs right after this node enters the tree, so report on the next frame.
	_record_run.call_deferred()


func set_defeat() -> void:
	_defeated = true
	title_label.text = "Derrota"
	play_jingle(true)


func play_jingle(defeat: bool = false) -> void:
	($DefeatStreamPlayer if defeat else $VictoryStreamPlayer).play()


func _stage_id() -> String:
	var scene := get_tree().current_scene
	return StageRegistry.id_of_scene(scene.scene_file_path) if scene != null else ""


func _show_facts(seconds: int, kills: int) -> void:
	PixelUI.clear(_facts)
	var facts: Array[String] = ["Tempo %02d:%02d" % [seconds / 60, seconds % 60], "Abates %d" % kills]
	if ApiClient.danger.current > 0:
		facts.append("Perigo %d" % ApiClient.danger.current)
	for fact in facts:
		var label := PixelUI.make_label(fact, 16, PixelUI.LIGHT_TEXT)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_facts.add_child(label)


func _record_run() -> void:
	await _report_run()
	continue_button.disabled = false
	continue_button.grab_focus()


## Sends the result of this hunt to the server.
func _report_run() -> void:
	var stage_id := _stage_id()
	if stage_id.is_empty():
		return
	_say("Registrando a caçada...")
	var cleared := not _defeated
	# Online, the server measures the run itself; this only says how it ended.
	if NetworkManager.stage.report_result(cleared, GameEvents.stage_kills, SpellBoons.fortune(self), _fallen):
		NetworkManager.stage.recorded.connect(_on_stage_recorded, CONNECT_ONE_SHOT)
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
		result = await ApiClient.stages.report(stage_id, cleared, GameEvents.stage_kills, SpellBoons.fortune(self), _fallen)
		# The answer of the online world may still arrive while this waits.
		if _recorded:
			return
		if result.ok or (int(result.status) > 0 and int(result.status) < 500):
			break
	if result.ok and result.data is Dictionary:
		_on_stage_recorded(_as_message(result.data))
	elif str(result.code) == "RUN_NOT_OPEN":
		_say("O servidor já encerrou esta caçada. Confira a mochila na cidade.")
	else:
		_say("A caçada não foi registrada. %s" % str(result.error))


func _on_server_error(_message: String) -> void:
	_refused = true


func _on_stage_recorded(result: Dictionary) -> void:
	_recorded = true
	_show_facts(int(result.get("timeSeconds", 0)), int(result.get("kills", 0)))
	_gains.show_result(result)


## The HTTP answer with the names of the online world's message.
static func _as_message(data: Dictionary) -> Dictionary:
	var message := data.duplicate()
	var run: Dictionary = data.get("run", {})
	message.merge({"timeSeconds": run.get("timeSeconds", 0), "kills": run.get("kills", 0)}, true)
	for currency: String in ["gold", "gems", "experience"]:
		message[currency + "Gained"] = data.get(currency, {}).get("gained", 0)
	var experience: Dictionary = data.get("experience", {})
	message.merge({"level": experience.get("level", 1), "levelsGained": experience.get("levelsGained", 0)}, true)
	return message


func _say(text: String) -> void:
	_gains.say(text)
