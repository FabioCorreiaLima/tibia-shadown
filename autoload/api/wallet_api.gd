class_name WalletApi
extends RefCounted
## Gems and gold, which only the server changes: daily tasks and gold,
## the revive, and buying from and selling to merchants.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_gems() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gems")
	if result.ok and result.data is Dictionary:
		set_gem_wallet(result.data)
	return result


## Stores the wallet answer; public so tests can feed it.
func set_gem_wallet(data: Dictionary) -> void:
	_api.revive_cost = int(data.get("reviveCost", _api.revive_cost))
	_api.set_gems(int(data.get("gems", 0)))


## The active character's three tasks for today, drawn by the server.
func daily_tasks() -> Dictionary:
	return await _api.player_request("GET", "/daily-tasks", null, "Entre com sua conta para ver as tarefas do dia.")


## Collects a finished task; the server pays the gems once.
func claim_daily_task(task_key: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/daily-tasks/%s/claim" % task_key.uri_encode(), null, "Entre com sua conta para receber a recompensa.")
	if result.ok and result.data is Dictionary:
		_api.set_gems(int(result.data.get("gems", _api.gems)))
	return result


## Pays the revive in the stage being played: through the world server, or
## through the run opened with the stage if the connection dropped.
func revive_in_stage() -> Dictionary:
	if not NetworkManager.in_stage.is_empty():
		var reply: Dictionary = await NetworkManager.revive()
		return _revive_answer({"ok": bool(reply.get("ok", false)), "error": str(reply.get("message", "")), "code": str(reply.get("code", ""))})
	if _api.stage_run.is_empty():
		return _api.fail(0, "Esta partida não foi iniciada no servidor.")
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/revive" % str(_api.stage_run.stage_id), {"runId": _api.stage_run.run_id}, "Entre com sua conta para usar gemas.")
	if result.ok and result.data is Dictionary:
		_api.set_gems(int(result.data.get("gems", 0)))
	return _revive_answer(result)


## The game asks for one revive in each run, so "already used" means that the
## first try was paid and only its answer got lost.
func _revive_answer(result: Dictionary) -> Dictionary:
	if not result.ok and str(result.code) == "REVIVE_USED":
		result["ok"] = true
		_api.refresh_gems()
	return result


func refresh_gold() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gold")
	if result.ok and result.data is Dictionary:
		set_gold_wallet(result.data)
	return result


## Stores the wallet answer; public so tests can feed it.
func set_gold_wallet(data: Dictionary) -> void:
	_api.gold_wallet = data.duplicate(true)
	_api.set_gold(int(data.get("gold", _api.gold)))


func daily_gold_taken() -> bool:
	var daily: Variant = _api.gold_wallet.get("daily")
	return daily is Dictionary and not bool(daily.get("available", true))


func claim_daily_gold() -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/gold/daily", null, "Entre com sua conta para receber a recompensa.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("balance", _api.gold)))
	if result.ok or result.code == "DAILY_CLAIMED":
		_api.gold_wallet["daily"] = {"available": false}
	return result


## Buys from a merchant ("" is the town market); the server takes the gold.
func shop_buy(merchant: String, item_key: String, quantity: int = 1) -> Dictionary:
	var body := {"merchant": merchant, "item": item_key, "quantity": quantity}
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/shop/buy", body, "Entre com sua conta para comprar.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
	return result


## Sells to a merchant from the bag the server keeps; the server pays the gold.
func shop_sell(item_key: String, quantity: int = 1, index: int = -1) -> Dictionary:
	var body := {"item": item_key, "quantity": quantity}
	if index >= 0:
		body["index"] = index
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/shop/sell", body, "Entre com sua conta para vender.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
	return result
