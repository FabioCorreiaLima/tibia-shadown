class_name StageBalance
extends RefCounted
## How strong the common monsters of a stage are. The level of the stage says
## the life and the blow of its average monster, so every stage is a fair fight
## for characters of its level; the roster only says which monster is stronger
## than its neighbours. Bosses don't use this: each has its own numbers
## (entities/bosses/data).

const HEALTH := 7.0
const HEALTH_PER_LEVEL := 0.08
const DAMAGE := 0.45
const DAMAGE_PER_LEVEL := 0.04
## A monster is never weaker or stronger than its neighbours by more than this.
const WEAKEST := 0.5
const STRONGEST := 2.5

var _health := 0.0
var _damage := 0.0
var _average_health := 1.0
var _average_damage := 1.0


## The balance of a stage of this level where these roster monsters live.
func _init(stage_level: int, monsters: Array[Dictionary]) -> void:
	var levels := maxi(stage_level - 1, 0)
	_health = HEALTH * (1.0 + HEALTH_PER_LEVEL * levels)
	_damage = DAMAGE * (1.0 + DAMAGE_PER_LEVEL * levels)
	_average_health = _average(monsters, "max_hp")
	_average_damage = _average(monsters, "projectile_damage")


func health_of(monster: Dictionary) -> float:
	return _health * _share(monster, "max_hp", _average_health)


func damage_of(monster: Dictionary) -> float:
	return _damage * _share(monster, "projectile_damage", _average_damage)


## The roster's numbers are far apart (100 to 9.200 of life): the square root
## keeps the order without making some monsters thirty times the others.
static func _share(monster: Dictionary, stat: String, average: float) -> float:
	return clampf(sqrt(float(monster.get(stat, average)) / average), WEAKEST, STRONGEST)


static func _average(monsters: Array[Dictionary], stat: String) -> float:
	var sum := 0.0
	for monster in monsters:
		sum += float(monster.get(stat, 0.0))
	return maxf(sum / maxi(monsters.size(), 1), 1.0)
