class_name BankApi
extends RefCounted
## The gold in the bank and the chests the banker opens. The numbers and signals
## stay on ApiClient, which keeps the public names and forwards here.

const SIGN_IN := "Entre com sua conta para usar o banco."

var _api: Node


func _init(api: Node) -> void:
	_api = api


## The gold in the bank; the server pays the interest owed on this visit.
func refresh_bank() -> Dictionary:
	return _keep(await _api.player_request("GET", "/bank", null, SIGN_IN))


func deposit(amount: int) -> Dictionary:
	return _keep(await _api.player_request("POST", "/bank/deposit", {"amount": amount}, SIGN_IN))


func withdraw(amount: int) -> Dictionary:
	return _keep(await _api.player_request("POST", "/bank/withdraw", {"amount": amount}, SIGN_IN))


func _keep(result: Dictionary) -> Dictionary:
	if result.ok and result.data is Dictionary:
		set_bank(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_bank(data: Dictionary) -> void:
	_api.bank = data.duplicate(true)
	if data.has("gold"):
		_api.set_gold(int(data["gold"]))


## What each chest can give and the chance of its key.
func refresh_chests() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/chests")
	if result.ok and result.data is Dictionary:
		_api.chest_rules = result.data
	return result


## Spends one key; the server rolls what was inside and sends the bag back.
func open_chest(chest: String) -> Dictionary:
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/chests/open", {"chest": chest}, "Entre com sua conta para abrir baús.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		_api.dust = int(result.data.get("dust", _api.dust))
		_api.apply_items(result.data.get("items"))
	return result
