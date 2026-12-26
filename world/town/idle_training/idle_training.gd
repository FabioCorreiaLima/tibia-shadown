class_name IdleTraining
extends Node
## Offline time, seen from the town: the button that starts the training at the
## camp, the trip to an offline hunt and the panel that counts until the player
## comes back. The server keeps the time and pays.

## The character left the town, or came back.
signal away_changed(away: bool)

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const REFRESH_SECONDS := 1.0

var _hud: TownHud
var _camp: TrainingGround   # null when the town has no training camp
var _busy := false          # waiting for the server
var _away := false


func setup(hud: TownHud, camp: TrainingGround) -> void:
	_hud = hud
	_camp = camp
	_hud.idle_pressed.connect(leave)
	_hud.away_panel.back_pressed.connect(_come_back)
	if _camp != null:
		_camp.training_changed.connect(func(_active: bool) -> void: refresh())
	ApiClient.idle.changed.connect(func(_status: Dictionary) -> void: refresh())
	ApiClient.stamina.changed.connect(refresh)
	var timer := Timer.new()
	timer.name = "IdleTrainingTimer"
	timer.wait_time = REFRESH_SECONDS
	timer.autostart = true
	timer.timeout.connect(refresh)
	add_child(timer)
	refresh()


## Shows the button at the camp or, while away, the panel.
func refresh() -> void:
	var away := ApiClient.idle.is_away()
	var at_camp := _camp != null and _camp.is_active()
	_hud.show_idle_button(at_camp and not away,
		"Treinar" + StaminaApi.price_tag(ApiClient.stamina.cost(StaminaApi.TRAINING)), _busy)
	_hud.away_panel.show_state(_busy)
	if away != _away:
		_away = away
		away_changed.emit(away)


## Leaves to hunt offline in this stage; without one, to train.
func leave(stage_id: String = "") -> void:
	if _busy:
		return
	_set_busy(true)
	var result: Dictionary = await ApiClient.idle.start(stage_id)
	_set_busy(false)
	if not result.ok:
		_hud.toast(str(result.error))


func _come_back() -> void:
	if _busy:
		return
	_set_busy(true)
	var result: Dictionary = await ApiClient.idle.claim()
	_set_busy(false)
	if result.ok:
		_hud.notice(_report(result.data))
	else:
		_hud.toast(str(result.error))


func _set_busy(on: bool) -> void:
	_busy = on
	refresh()


## What the time away paid.
func _report(paid: Dictionary) -> String:
	var hunted := paid.get("stageId") != null
	var title := "Caçada offline" if hunted else "Treino"
	var earned := _number(paid.get("experience" if hunted else "training"), "gained")
	if earned <= 0:
		return "%s: pouco tempo, ainda não rendeu nada." % title
	if not hunted:
		return "%s: +%s. Gaste em Menu > Treino." % [title, PixelUI.count_text(earned, "ponto", "pontos")]
	var text := "%s: +%d de experiência" % [title, earned]
	text += ", +%d de ouro" % _number(paid.get("gold"), "gained")
	var found: Array = paid.get("loot", [])
	if not found.is_empty():
		text += " e " + PixelUI.count_text(found.size(), "item", "itens")
	var lines: Array[String] = [text + "."]
	if int(paid.get("lootLost", 0)) > 0:
		lines.append("Mochila cheia: %s para trás." % PixelUI.count_text(int(paid["lootLost"]), "item ficou", "itens ficaram"))
	lines.append_array(HuntGains.sold_lines(paid.get("sold")))
	return "\n".join(lines + GearNews.lines(paid.get("gear")))


func _number(data: Variant, key: String) -> int:
	return int((data as Dictionary).get(key, 0)) if data is Dictionary else 0
