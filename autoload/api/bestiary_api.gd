class_name BestiaryApi
extends ApiPart
## How many monsters of each kind the character beat, what they still pay and
## how much harder it hits them for it.

## From the server: [{kills, damagePercent, gems}], the easiest first.
var steps: Array = []
## Monster id -> {key, name, level, kills, claimed, gold: gold of each step}.
var monsters: Dictionary = {}


func forget() -> void:
	steps = []
	monsters = {}


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/bestiary")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	steps = data.get("steps", [])
	monsters = {}
	for monster: Dictionary in data.get("monsters", []):
		monsters[str(monster["key"])] = monster


## Collects every prize of this monster that is waiting.
func claim(monster_id: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/bestiary/%s/claim" % monster_id.uri_encode())
	if answered(result):
		monsters[monster_id] = result.data["monster"]
		_api.take_balance(result.data)
	return result


func kills_of(monster_id: String) -> int:
	return int((monsters.get(monster_id, {}) as Dictionary).get("kills", 0))


## Steps these kills reached.
func reached(monster_id: String) -> int:
	return steps.filter(func(step: Dictionary) -> bool: return kills_of(monster_id) >= int(step["kills"])).size()


## The prizes to collect: {gold, gems}; both 0 when there is none.
func waiting(monster_id: String) -> Dictionary:
	var prize := {"gold": 0, "gems": 0}
	var monster: Dictionary = monsters.get(monster_id, {})
	for step in range(int(monster.get("claimed", 0)), reached(monster_id)):
		prize["gold"] += int(monster["gold"][step])
		prize["gems"] += int(steps[step]["gems"])
	return prize


func has_prize(monster_id: String) -> bool:
	return int((monsters.get(monster_id, {}) as Dictionary).get("claimed", 0)) < reached(monster_id)


## Extra damage against it, in percent.
func damage_percent(monster_id: String) -> int:
	var step := reached(monster_id)
	return int(steps[step - 1]["damagePercent"]) if step > 0 else 0
