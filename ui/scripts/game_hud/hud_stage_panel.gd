class_name HudStagePanel
extends VBoxContainer
## Right side of the stage HUD: the clock, gold, kills and gems.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _arena_time: ArenaTimeManager
var _time_label: Label
var _gold_label: Label
var _kills_label: Label
var _gems_label: Label


func _init() -> void:
	HudParts.passive(self, 4)
	var clock := HudParts.panel(Vector2(126, 0))
	add_child(clock)
	_time_label = HudParts.outlined_label(30, PixelUI.INK)
	_time_label.name = "TimeLabel"
	_time_label.text = "0:00"
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(_time_label)
	var counts := HudParts.passive(HBoxContainer.new(), 4)
	add_child(counts)
	_gold_label = HudParts.stat_chip(counts, "gold")
	_kills_label = HudParts.stat_chip(counts, "skull")
	var gem_row := HudParts.passive(HBoxContainer.new(), 4)
	add_child(gem_row)
	_gems_label = HudParts.stat_chip(gem_row, "gem")
	_gems_label.name = "GemsLabel"


func _ready() -> void:
	GameEvents.enemy_killed.connect(_refresh_counts)
	ApiClient.wallet.gems_changed.connect(func(_gems: int) -> void: _refresh_counts())
	_refresh_counts()


func _process(_delta: float) -> void:
	_refresh_time()


func show_time_of(arena_time: ArenaTimeManager) -> void:
	_arena_time = arena_time
	_refresh_time()


## The clock counts down to the end of the hunt; then the boss takes over.
func _refresh_time() -> void:
	if _arena_time == null:
		return
	if _arena_time.boss_time:
		_time_label.text = "Chefe"
		return
	var seconds := floori(_arena_time.timer.time_left)
	_time_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func _refresh_counts() -> void:
	_gold_label.text = str(PlayerInventory.gold())
	_kills_label.text = str(GameEvents.stage_kills)
	# Below zero: the server hasn't said yet.
	_gems_label.text = str(ApiClient.wallet.gems) if ApiClient.wallet.gems >= 0 else "-"
