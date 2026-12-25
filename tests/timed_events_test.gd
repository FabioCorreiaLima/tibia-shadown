extends SceneTree
## The town shows the running timed event, or the next one, in its top bar.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	var banner: Label = town.find_child("EventBanner", true, false)
	_check(banner != null, "the town has an event banner")
	_check(town.find_child("EventRefreshTimer", true, false) != null, "the banner refreshes itself")
	api.daily.events = {"active": [{"key": "hora_dourada", "title": "Hora dourada", "description": "Caçadas dão 50% a mais de experiência.", "when": "até 21:00"}],
		"upcoming": [{"key": "chuva_de_gemas", "title": "Chuva de gemas", "when": "amanhã às 14:00"}]}
	api.daily.events_changed.emit(api.daily.events)
	_check(banner != null and banner.visible and banner.text == "Hora dourada agora: Caçadas dão 50% a mais de experiência. Vale até 21:00.", "a running event comes first")
	api.daily.events = {"active": [], "upcoming": [{"key": "chuva_de_gemas", "title": "Chuva de gemas", "when": "sábado às 14:00"}]}
	api.daily.events_changed.emit(api.daily.events)
	_check(banner != null and banner.text == "Próximo evento: Chuva de gemas, sábado às 14:00.", "otherwise the next event")
	api.daily.events = {}
	api.daily.events_changed.emit(api.daily.events)
	_check(banner != null and not banner.visible, "no events hides the banner")
	if _failures.is_empty():
		print("TIMED_EVENTS_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)
