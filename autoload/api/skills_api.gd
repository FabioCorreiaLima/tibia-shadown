class_name SkillsApi
extends ApiPart
## The training points of the character and what they raised: attack and defense.

const ATTACK := "attack"
const DEFENSE := "defense"

## Points not spent yet.
var points := 0
## "attack"/"defense" -> {step, steps, percent, cost, nextPercent}; cost and
## nextPercent are null at the top. Empty until known.
var skills: Dictionary = {}


func forget() -> void:
	points = 0
	skills = {}


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/skills")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	points = int(data.get("points", 0))
	skills = {}
	for skill: Dictionary in data.get("skills", []):
		skills[str(skill["skill"])] = skill


## Spends points on the next step of this skill.
func train(skill: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/skills/train", {"skill": skill})
	if answered(result):
		apply(result.data)
	return result


## Points a hunt, the camp or a mission paid: {gained, points}.
func take_points(raw: Variant) -> void:
	if raw is Dictionary:
		points = int(raw.get("points", points))


## What the skill gives, in percent.
func percent(skill: String) -> float:
	return float((skills.get(skill, {}) as Dictionary).get("percent", 0.0))


## 5.0 -> "5%", 5.5 -> "5,5%".
static func percent_text(value: float) -> String:
	return ("%.1f" % value).trim_suffix(".0").replace(".", ",") + "%"
