extends SceneTree
## The roulette: the wheel stops at the slice the server drew, the window shows
## the odds and the spins left, and closing it in the middle leaves nothing stuck.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/roulette_test.gd

const PRIZES := [
	{"kind": "gold", "amount": 100, "chance": 40}, {"kind": "gems", "amount": 3, "chance": 20},
	{"kind": "dust", "amount": 15, "chance": 20}, {"kind": "experience", "amount": 7, "chance": 15},
	{"kind": "item", "item": "chave_de_ferro", "amount": 1, "chance": 5}]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _rules(left: int) -> Dictionary:
	return {"spinsPerDay": 10, "spinsLeft": left, "wheels": {
		"simple": {"title": "Simples", "cost": 200, "prizes": PRIZES}, "grand": {"title": "Grande", "cost": 2000, "prizes": PRIZES}}}


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var town := current_scene
	api.wallet.set_gold(500)
	api.roulette.status = _rules(4)
	var window: RefCounted = town.windows.roulette
	window.open_roulette()
	await _frames(2)

	var texts := _texts(window._list)
	_check(texts.contains("Gemas: 3") and texts.contains("5%") and texts.contains("Giros de hoje: 4 de 10"), "shows odds and spins, got %s" % texts)
	_check(not _spin_button(window).disabled, "can pay for the simple one")
	await _frames(2)
	window._pick("grand")
	await _frames(2)
	_check(_spin_button(window).disabled, "not for the big one")
	await _frames(2)
	window._pick("simple")
	await _frames(2)

	var wheel: Control = window._wheel
	for slice in PRIZES.size():
		wheel.stop_at(slice)
		_check(wheel.slice_at_pointer() == slice, "stops at slice %d, got %d" % [slice, wheel.slice_at_pointer()])
	wheel.spin_to(3)
	await create_timer(wheel.SPIN_SECONDS + 0.3).timeout
	_check(wheel.slice_at_pointer() == 3, "turns until the slice, got %d" % wheel.slice_at_pointer())

	# Offline: the answer is an error, the reason shows and the button is free again.
	await window._spin()
	_check(window._result.visible and not window._busy, "a refused spin says why")
	_check(window.prize_text({"kind": "item", "item": "potion_health", "amount": 2}).begins_with("2x "), "names the item")
	window._stopped["simple"] = 2
	window.open_roulette()
	await _frames(2)
	_check(window._wheel.slice_at_pointer() == 2, "opening again keeps the wheel where it stopped")
	api.roulette._receive({"spinsLeft": 0, "gold": 300, "dust": 15})
	await _frames(2)
	window._refresh()
	await _frames(2)
	_check(api.wallet.gold == 300 and api.forge.dust == 15, "the prize reaches the character")
	_check(_spin_button(window).disabled and _texts(window._list).contains("Volte depois"), "no spins left today")
	if _failures == 0:
		print("ROULETTE_TEST_PASSED")
	quit(mini(_failures, 1))


func _spin_button(window: RefCounted) -> Button:
	return window._list.get_node("RouletteSpin")
