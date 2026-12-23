class_name IdleTraining
extends Node
## The idle training button of the town: starts the training at the camp and
## collects it anywhere. The server keeps the time and pays the experience.

## How often the experience on the button is counted on.
const REFRESH_SECONDS := 20.0

var _hud: TownHud
var _camp: TrainingGround   # null when the town has no training camp
var _busy := false          # waiting for the server


func setup(hud: TownHud, camp: TrainingGround) -> void:
	_hud = hud
	_camp = camp
	_hud.idle_pressed.connect(_on_pressed)
	if _camp != null:
		_camp.training_changed.connect(func(_active: bool) -> void: refresh())
	ApiClient.idle_training_changed.connect(func(_status: Dictionary) -> void: refresh())
	ApiClient.stamina_changed.connect(refresh)
	var timer := Timer.new()
	timer.name = "IdleTrainingTimer"
	timer.wait_time = REFRESH_SECONDS
	timer.autostart = true
	timer.timeout.connect(refresh)
	add_child(timer)
	refresh()


## Text and visibility of the button: shown at the camp, and anywhere while
## training so the experience can be collected.
func refresh() -> void:
	var training := ApiClient.is_idle_training()
	var at_camp := _camp != null and _camp.is_active()
	var text := "Começar treino parado" + StaminaApi.price_tag(ApiClient.stamina_cost(StaminaApi.TRAINING))
	if training:
		var ready_now := ApiClient.idle_training_experience_now()
		text = "Treino parado: %d de experiência (receber)" % ready_now if ready_now > 0 \
			else "Treino parado. Antes de %d minutos ele não dá experiência." % _rule("minMinutes", 10)
	_hud.show_idle_button(training or at_camp, text, _busy)


func _on_pressed() -> void:
	if _busy:
		return
	_busy = true
	refresh()
	if ApiClient.is_idle_training():
		await _claim()
	else:
		await _start()
	_busy = false
	refresh()


func _claim() -> void:
	var result: Dictionary = await ApiClient.claim_idle_training()
	if not result.ok:
		_hud.toast("Não deu para terminar o treino agora.")
		return
	var experience: Variant = result.data.get("experience")
	var gained := int((experience as Dictionary).get("gained", 0)) if experience is Dictionary else 0
	if gained > 0:
		_hud.toast("Treino terminado: +%d de experiência." % gained)
	else:
		_hud.toast("Treino terminado. Antes de %d minutos ele não dá experiência." % _rule("minMinutes", 10))


func _start() -> void:
	var result: Dictionary = await ApiClient.start_idle_training()
	if not result.ok:
		_hud.toast(str(result.error))
		return
	_hud.toast("Treino parado começou: %d de experiência por hora, até %d horas. Para caçar, receba o treino antes." % [
		_rule("experiencePerHour", 6), _rule("maxHours", 12)])


## One of the server's training rules, with the old value as fallback.
func _rule(key: String, fallback: int) -> int:
	var rules: Variant = ApiClient.idle_training.get("rules")
	return int((rules as Dictionary).get(key, fallback)) if rules is Dictionary else fallback
