extends SceneTree
## The VIP and the exchange of gems: what the windows show and refuse.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/vip_test.gd

const RULES := {"maxOffers": 5, "minGems": 5, "maxGems": 5000, "minGold": 2, "maxGold": 1000000, "feePercent": 5}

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


func _status(active: bool) -> Dictionary:
	return {"active": active, "until": "2030-05-20T15:00:00.000Z" if active else null,
		"plans": [{"key": "week", "title": "VIP de 7 dias", "days": 7, "gems": 300}, {"key": "month", "title": "VIP de 30 dias", "days": 30, "gems": 1000}],
		"benefits": {"stamina": {"max": 60, "secondsPerPoint": 300}, "experiencePercent": 10, "marketListings": 20}}


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	await _check_vip(api)
	await _check_exchange(api)
	_check_potion(api)
	if _failures == 0:
		print("VIP_TEST_PASSED")
	quit(mini(_failures, 1))


func _check_vip(api: Node) -> void:
	api.wallet.set_gems(400)
	api.town.apply({"vip": _status(false)})
	var window: RefCounted = current_scene.windows.vip
	window.open_vip()
	await _frames(2)
	_check(_texts(window._list).contains("Até 60 de stamina, e um ponto a cada 5 minutos"), "says what it gives")
	_check(not (window._list.find_child("VipBuy_week", true, false) as Button).disabled, "400 gems pay a week")
	_check((window._list.find_child("VipBuy_month", true, false) as Button).disabled, "but not a month")
	api.vip.apply(_status(true))
	window._refresh()
	await _frames(2)
	_check(_texts(window._list).contains("VIP até 20/05/2030"), "says until when: %s" % api.vip.until_text())
	(window._list.find_child("VipExchange", true, false) as Button).pressed.emit()
	await _frames(2)
	_check(is_instance_valid(current_scene.windows.gem_exchange._list), "opens the exchange")


func _check_exchange(api: Node) -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	api.unlocks.levels["market"] = inventory.player_level()
	api.wallet.set_gold(1500)
	api.gem_exchange.apply({"rules": RULES,
		"offers": [{"id": 4, "sellerId": 9, "sellerName": "Bia", "gems": 50, "gold": 1200}],
		"mine": [{"id": 7, "sellerId": 1, "sellerName": "Eu", "gems": 10, "gold": 600}]})
	var window: RefCounted = current_scene.windows.gem_exchange
	window._refresh()
	await _frames(2)
	_check(_texts(window._list).contains("Bia vende. Cada gema sai por 24,0 de ouro."), "the offer and the price of each gem")
	_check(window._list.find_child("ExchangeBuy_4", true, false) != null, "it can be bought")
	window._pick("sell")
	await _frames(3)
	_check(window._list.find_child("ExchangeCancel_7", true, false) != null, "the own offer can be taken back")
	(window._list.find_child("ExchangeGold", true, false) as SpinBox).value = 1000
	_check(_texts(window._list).contains("Você recebe 950 de ouro"), "the fee is said before")
	api.unlocks.levels["market"] = inventory.player_level() + 1
	window._refresh()
	await _frames(2)
	_check(window._list.find_child("ExchangeSell", true, false) == null, "closed below the level")


## The stamina potion is refused before it is spent for nothing.
func _check_potion(api: Node) -> void:
	var stamina := {"current": 10, "max": 30, "secondsPerPoint": 600, "nextIn": 600, "costs": {}, "potion": {"points": 10, "available": true}}
	api.stamina.apply(stamina)
	_check(api.stamina.potion_problem().is_empty(), "the potion can be drunk")
	stamina["potion"] = {"points": 10, "available": false}
	api.stamina.apply(stamina)
	_check(api.stamina.potion_problem().contains("Amanhã"), "one a day")
	stamina["current"] = 30
	api.stamina.apply(stamina)
	_check(api.stamina.potion_problem().contains("cheia"), "not when it is full")
