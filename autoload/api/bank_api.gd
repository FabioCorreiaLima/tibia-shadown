class_name BankApi
extends ApiPart
## The gold in the bank and the chests the banker opens.

const SIGN_IN := "Entre com sua conta para usar o banco."

## What it holds, earns and the rules.
var account: Dictionary = {}
## The chests of the banker, the same for everyone.
var chest_rules: Dictionary = {}


func forget() -> void:
	apply({})


## The gold in the bank; the server pays the interest owed on this visit.
func refresh() -> Dictionary:
	return _keep(await _api.player_request("GET", "/bank", null, SIGN_IN))


func deposit(amount: int) -> Dictionary:
	return _keep(await _api.player_request("POST", "/bank/deposit", {"amount": amount}, SIGN_IN))


func withdraw(amount: int) -> Dictionary:
	return _keep(await _api.player_request("POST", "/bank/withdraw", {"amount": amount}, SIGN_IN))


func _keep(result: Dictionary) -> Dictionary:
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	account = data.duplicate(true)
	_api.take_balance(data)


## What each chest can give and the chance of its key.
func refresh_chests() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/chests")
	if answered(result):
		chest_rules = result.data
	return result


## Spends one key; the server rolls what was inside and sends the bag back.
func open_chest(chest: String) -> Dictionary:
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/chests/open", {"chest": chest}, "Entre com sua conta para abrir baús.")
	if answered(result):
		_api.take_balance(result.data)
	return result
