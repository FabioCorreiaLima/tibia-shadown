class_name DuelReplay
extends VBoxContainer
## Plays back a ranked duel the server already fought: two health bars that
## drop turn by turn, then the result. Nothing here decides the duel.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## Seconds between two turns of the replay.
const TURN_SECONDS := 0.16

signal finished

var _duel: Dictionary = {}
var _own_id := 0
var _bars: Array[ProgressBar] = []
var _lines: Array[Label] = []
var _result: Label
var _turn := 0
var _wait := 0.0
var _done := false


func setup(duel: Dictionary, own_id: int) -> void:
	_duel = duel
	_own_id = own_id
	add_theme_constant_override("separation", 8)
	for key in ["challenger", "opponent"]:
		var p: Dictionary = duel.get(key, {})
		var name_label := PixelUI.make_label("%s, nível %d" % [str(p.get("name", "")), int(p.get("level", 1))], 15,
			PixelUI.GOLD if int(p.get("id", 0)) == own_id else PixelUI.LIGHT_TEXT, false)
		name_label.name = "Name_%s" % key
		add_child(name_label)
		var bar := ProgressBar.new()
		bar.name = "Health_%s" % key
		bar.custom_minimum_size = Vector2(0, 16)
		bar.max_value = maxf(1.0, float(p.get("health", 1)))
		bar.value = bar.max_value
		bar.show_percentage = false
		PixelUI.style_progress_bar(bar, PixelUI.GREEN)
		add_child(bar)
		_bars.append(bar)
		var line := PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
		line.name = "Hit_%s" % key
		add_child(line)
		_lines.append(line)
	_result = PixelUI.make_label("", 16, PixelUI.GOLD, true)
	_result.name = "DuelResult"
	add_child(_result)


func turns() -> Array:
	return _duel.get("turns", [])


func is_done() -> bool:
	return _done


## Jumps to the end at once (used by the skip button and by tests).
func skip() -> void:
	while not _done:
		_step()


func _process(delta: float) -> void:
	if _done:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = TURN_SECONDS
		_step()


func _step() -> void:
	var all := turns()
	if _turn >= all.size():
		_finish()
		return
	var t: Dictionary = all[_turn]
	_turn += 1
	var target := 1 if int(t.get("by", 1)) == 1 else 0
	_bars[target].value = maxf(0.0, float(t.get("left", 0)))
	_lines[target].text = "-%d%s" % [int(t.get("damage", 0)), " crítico!" if bool(t.get("crit", false)) else ""]


func _finish() -> void:
	_done = true
	var left: Array = _duel.get("healthLeft", [])
	for i in mini(left.size(), _bars.size()):
		_bars[i].value = maxf(0.0, float(left[i]))
	_result.text = result_text(_duel, _own_id)
	finished.emit()


## The result as the character who watches it reads it.
static func result_text(duel: Dictionary, own_id: int) -> String:
	var winner_id := int(duel.get("winnerId", 0)) if duel.get("winnerId") != null else 0
	var points: Dictionary = duel.get("points", {})
	if winner_id == 0:
		return "Empate. Cada um ganha %d ponto na temporada." % int(points.get("draw", 1))
	var winner_name := str(duel.get("challenger", {}).get("name", "")) if winner_id == int(duel.get("challenger", {}).get("id", -1)) else str(duel.get("opponent", {}).get("name", ""))
	if winner_id == own_id:
		return "Você venceu! +%d pontos na temporada e %d de ouro." % [int(points.get("win", 3)), int(duel.get("goldGained", 0))]
	if own_id > 0 and (own_id == int(duel.get("challenger", {}).get("id", -1)) or own_id == int(duel.get("opponent", {}).get("id", -1))):
		return "%s venceu este duelo." % winner_name
	return "%s venceu." % winner_name
