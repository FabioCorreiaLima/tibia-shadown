class_name HuntStatistics
extends Node
## What happened in this hunt, for the window at its end: the damage of each
## spell, the monsters that fell and who hurt the character. What the
## hunt pays is worked out by the server, which only takes `fallen` for the bestiary.

## Seconds of play, without the pauses.
var seconds := 0.0
var healed := 0.0
## Spell name (or EntityBase.WEAPON) -> life taken from enemies.
var dealt: Dictionary = {}
## Monster name -> life taken from the character.
var taken_from: Dictionary = {}
## DamageCalculator.Element (-1 for none) -> life taken from the character.
var taken_as: Dictionary = {}
## Monster name -> how many fell.
var kills: Dictionary = {}
## Monster id -> how many fell; bosses are not in the bestiary.
var fallen: Dictionary = {}
## Monster name -> its picture.
var pictures: Dictionary = {}


static func of_stage(tree: SceneTree) -> HuntStatistics:
	return tree.get_first_node_in_group(Groups.HUNT_STATISTICS) as HuntStatistics


static func total(amounts: Dictionary) -> float:
	return amounts.values().reduce(func(sum: float, amount: float) -> float: return sum + amount, 0.0)


## The keys of these amounts, the largest first.
static func ranked(amounts: Dictionary) -> Array:
	var keys := amounts.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return amounts[a] > amounts[b])
	return keys


func _init(player: Player) -> void:
	name = "HuntStatistics"
	add_to_group(Groups.HUNT_STATISTICS)
	player.damage_dealt.connect(func(source: String, amount: float) -> void: _add(dealt, source, amount))
	player.damage_taken.connect(_on_damage_taken)
	player.health_component.healed.connect(func(amount: float) -> void: healed += amount)
	GameEvents.enemy_died.connect(_on_enemy_died)


func _process(delta: float) -> void:
	seconds += delta


func _on_damage_taken(attacker: String, element: int, amount: float) -> void:
	_add(taken_from, attacker, amount)
	_add(taken_as, element, amount)


func _on_enemy_died(enemy: Node2D, _data: Resource) -> void:
	if not enemy is EnemyBase:
		return
	var monster := (enemy as EnemyBase).title()
	_add(kills, monster, 1.0)
	var id := StageCreatures.id_of(enemy)
	if not id.is_empty():
		fallen[id] = int(fallen.get(id, 0)) + 1
	if not pictures.has(monster):
		pictures[monster] = StageCreatures.picture_of(enemy)


static func _add(amounts: Dictionary, key: Variant, amount: float) -> void:
	if amount > 0.0:
		amounts[key] = float(amounts.get(key, 0.0)) + amount
