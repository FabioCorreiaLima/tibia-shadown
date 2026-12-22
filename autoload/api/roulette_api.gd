class_name RouletteApi
extends RefCounted
## The town's roulette. The server draws the slice and gives the prize; the
## game only shows it. The numbers and signals stay on ApiClient.

const SIGN_IN := "Entre com sua conta para girar a roleta."

var _api: Node


func _init(api: Node) -> void:
	_api = api


## The wheels, with what each prize is worth to this character, and the spins left today.
func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/roulette", null, SIGN_IN)
	if result.ok and result.data is Dictionary:
		_api.roulette = result.data
	return result


## Pays for one spin. The answer tells the slice where it stopped and the prize,
## which is already the character's.
func spin(wheel: String) -> Dictionary:
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/roulette/spin", {"wheel": wheel}, SIGN_IN)
	if result.ok and result.data is Dictionary:
		_receive(result.data)
	return result


func _receive(data: Dictionary) -> void:
	_api.roulette["spinsLeft"] = int(data.get("spinsLeft", 0))
	_api.set_gold(int(data.get("gold", _api.gold)))
	if data.has("gems"):
		_api.set_gems(int(data["gems"]))
	_api.dust = int(data.get("dust", _api.dust))
	var experience: Variant = data.get("experience")
	if experience is Dictionary:
		_api.apply_server_level(int(experience.get("level", 1)), int(experience.get("experience", 0)))
	if data.has("items"):
		_api.apply_items(data["items"])
