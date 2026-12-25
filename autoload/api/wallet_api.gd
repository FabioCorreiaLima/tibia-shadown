class_name WalletApi
extends ApiPart
## Gems and gold, which only the server changes: daily tasks and gold,
## and buying from and selling to merchants.

signal gems_changed(gems: int)
signal gold_changed(gold: int)

## -1 until the server's first answer.
var gems := -1
var gold := -1
var _daily_prize_taken := false


func forget() -> void:
	_daily_prize_taken = false
	set_gems(-1)
	set_gold(-1)


func refresh_gems() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gems")
	if answered(result):
		apply_gems(result.data)
	return result


## Stores the wallet answer; public so tests can feed it.
func apply_gems(data: Dictionary) -> void:
	_api.stages.revive_cost = int(data.get("reviveCost", _api.stages.revive_cost))
	set_gems(int(data.get("gems", 0)))


## The active character's three tasks for today, drawn by the server.
func daily_tasks() -> Dictionary:
	return await _api.player_request("GET", "/daily-tasks", null, "Entre com sua conta para ver as tarefas do dia.")


## Collects a finished task; the server pays the gems once.
func claim_daily_task(task_key: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/daily-tasks/%s/claim" % task_key.uri_encode(), null, "Entre com sua conta para receber a recompensa.")
	if answered(result):
		set_gems(int(result.data.get("gems", gems)))
	return result


func refresh_gold() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/gold")
	if answered(result):
		apply_gold(result.data)
	return result


## Stores the wallet answer; public so tests can feed it.
func apply_gold(data: Dictionary) -> void:
	var daily: Variant = data.get("daily")
	_daily_prize_taken = daily is Dictionary and not bool(daily.get("available", true))
	set_gold(int(data.get("gold", gold)))


func daily_gold_taken() -> bool:
	return _daily_prize_taken


func claim_daily_gold() -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/gold/daily", null, "Entre com sua conta para receber a recompensa.")
	if answered(result):
		set_gold(int(result.data.get("balance", gold)))
	if result.ok or result.code == "DAILY_CLAIMED":
		_daily_prize_taken = true
	return result


## Buys from a merchant ("" is the town market); the server takes the gold.
func buy(merchant: String, item_key: String, quantity: int = 1) -> Dictionary:
	var body := {"merchant": merchant, "item": item_key, "quantity": quantity}
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/shop/buy", body, "Entre com sua conta para comprar.")
	if answered(result):
		_api.take_balance(result.data)
	return result


## Sells to a merchant from the bag the server keeps; the server pays the gold.
func sell(item_key: String, quantity: int = 1, index: int = -1) -> Dictionary:
	var body := {"item": item_key, "quantity": quantity}
	if index >= 0:
		body["index"] = index
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/shop/sell", body, "Entre com sua conta para vender.")
	if answered(result):
		_api.take_balance(result.data)
	return result


func set_gems(value: int) -> void:
	if value != gems:
		gems = value
		gems_changed.emit(gems)


func set_gold(value: int) -> void:
	if value != gold:
		gold = value
		gold_changed.emit(gold)
