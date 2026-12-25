class_name RouletteApi
extends ApiPart
## The town's roulette. The server draws the slice and gives the prize; the
## game only shows it.

const SIGN_IN := "Entre com sua conta para girar a roleta."

## {wheels, spinsPerDay, spinsLeft}.
var status: Dictionary = {}


func forget() -> void:
	status = {}


## The wheels, with what each prize is worth to this character, and the spins left today.
func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/roulette", null, SIGN_IN)
	if answered(result):
		status = result.data
	return result


## Pays for one spin. The answer tells the slice where it stopped and the prize,
## which is already the character's.
func spin(wheel: String) -> Dictionary:
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/roulette/spin", {"wheel": wheel}, SIGN_IN)
	if answered(result):
		_receive(result.data)
	return result


func _receive(data: Dictionary) -> void:
	status["spinsLeft"] = int(data.get("spinsLeft", 0))
	_api.take_balance(data)
	_api.character.take_experience(data.get("experience"))
