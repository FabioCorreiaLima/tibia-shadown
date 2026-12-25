class_name DangerApi
extends ApiPart
## Danger levels: what each stage has unlocked and what the chosen level changes.

## Mirrors the server's DANGER_RULES until it answers.
var rules := {"maxLevel": 10, "monsterHealthPerLevel": 0.3, "monsterDamagePerLevel": 0.15, "experiencePerLevel": 0.25, "gemsPerLevel": 2}
## The highest level the character may pick, by stage.
var unlocked: Dictionary = {}
## The level of the trip being played; 0 is normal.
var current := 0


func forget() -> void:
	unlocked = {}
	current = 0



## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		rules.merge(data.rules, true)
	unlocked = {}
	for item in data.get("items", []):
		if item is Dictionary:
			unlocked[str(item.get("stageId", ""))] = int(item.get("unlocked", 0))


func unlocked_for(stage_id: String) -> int:
	return int(unlocked.get(stage_id, 0))


func health_multiplier() -> float:
	return 1.0 + float(rules.get("monsterHealthPerLevel", 0.0)) * current


func damage_multiplier() -> float:
	return 1.0 + float(rules.get("monsterDamagePerLevel", 0.0)) * current


func experience_multiplier() -> float:
	return 1.0 + float(rules.get("experiencePerLevel", 0.0)) * current
