class_name WalletApi
extends RefCounted
## Gems and gold, which only the server changes: daily tasks and gold,
## the revive, and buying from and selling to merchants.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_gems() -> WalletResponse:
	if not _api.has_active_player():
		_api._fail(0, "Offline")
		return WalletResponse.new()
	var result: Dictionary = await _api.request("GET", "/players/%d/gems" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		_api.revive_cost = int(result.data.get("reviveCost", _api.revive_cost))
		_api._set_gems(int(result.data.get("gems", 0)))
		return WalletResponse.from_gems_dict(result.data)
	return WalletResponse.new()


## The active character's three tasks for today, drawn by the server.
func daily_tasks() -> DailyTasksResponse:
	if not _api.has_active_player():
		_api._fail(0, "Entre com sua conta para ver as tarefas do dia.")
		return DailyTasksResponse.new()
	var result: Dictionary = await _api.request("GET", "/players/%d/daily-tasks" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		return DailyTasksResponse.from_dict(result.data)
	return DailyTasksResponse.new()


## Collects a finished task; the server pays the gems once.
func claim_daily_task(task_key: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para receber a recompensa.")
	var path := "/players/%d/daily-tasks/%s/claim" % [int(_api.active_player.id), task_key.uri_encode()]
	var result: Dictionary = await _api.request("POST", path)
	if result.ok and result.data is Dictionary:
		_api._set_gems(int(result.data.get("gems", _api.gems)))
	return result


## Pays the revive in the stage being played: online through the world
## server, solo through the run the server is timing.
func revive_in_stage() -> Dictionary:
	var network: Node = _api.get_node_or_null("/root/NetworkManager")
	if network != null and not str(network.in_stage).is_empty():
		var reply: Dictionary = await network.revive()
		return {"ok": bool(reply.get("ok", false)), "error": str(reply.get("message", ""))}
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para usar gemas.")
	if _api._run.is_empty():
		return _api._fail(0, "Esta partida não foi iniciada no servidor.")
	var path := "/players/%d/stages/%s/revive" % [int(_api.active_player.id), str(_api._run.stage_id)]
	var result: Dictionary = await _api.request("POST", path, {"runId": _api._run.run_id})
	if result.ok and result.data is Dictionary:
		_api._set_gems(int(result.data.get("gems", 0)))
	return result


func refresh_gold() -> WalletResponse:
	if not _api.has_active_player():
		_api._fail(0, "Offline")
		return WalletResponse.new()
	var result: Dictionary = await _api.request("GET", "/players/%d/gold" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_gold_wallet(result.data)
		return WalletResponse.from_gold_dict(result.data)
	return WalletResponse.new()


## Stores the wallet answer; public so tests can feed it.
func set_gold_wallet(data: Dictionary) -> void:
	var resp := WalletResponse.from_gold_dict(data)
	_api.gold_wallet = data.duplicate(true)
	_api._set_gold(resp.gold)


func daily_gold_available() -> bool:
	var resp := WalletResponse.from_gold_dict(_api.gold_wallet)
	return resp.daily_gold_available()


func claim_daily_gold() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para receber a recompensa.")
	var result: Dictionary = await _api.request("POST", "/players/%d/gold/daily" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		_api._set_gold(int(result.data.get("balance", _api.gold)))
		if _api.gold_wallet.get("daily") is Dictionary:
			_api.gold_wallet.daily["available"] = false
	return result


## Buys from a merchant ("" is the town market); the server takes the gold.
func shop_buy(merchant: String, item_key: String, quantity: int = 1) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para comprar.")
	var body := {"merchant": merchant, "item": item_key, "quantity": quantity}
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/shop/buy" % int(_api.active_player.id), body)
	if result.ok and result.data is Dictionary:
		_api._set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
	return result


## Sells to a merchant from the bag the server keeps; the server pays the gold.
func shop_sell(item_key: String, quantity: int = 1) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para vender.")
	var body := {"item": item_key, "quantity": quantity}
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/shop/sell" % int(_api.active_player.id), body)
	if result.ok and result.data is Dictionary:
		_api._set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
	return result
