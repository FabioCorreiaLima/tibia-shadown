class_name SpellBoons
extends Node
## What the support spells that are always on give in a stage (SpellData.boons),
## summed and put on the player. Each boon is a share, except "fortune", which
## counts steps of more items (the server says what a step is worth):
##   power         damage added
##   protection    damage not taken
##   haste         speed added
##   regeneration  life given back, as a share of NATURAL_REGENERATION
##   experience    worth added to each vial
##   pickup        reach added to what the player collects
##   fortune       luck with the items of the monsters

const NATURAL_REGENERATION := 0.01
const REGENERATION_SECONDS := 2.0

var _player: EntityBase
var _totals: Dictionary[String, float] = {}
var _modifier := -1


func _init(player: EntityBase) -> void:
	name = "SpellBoons"
	_player = player
	add_to_group(Groups.SPELL_BOONS)


func _ready() -> void:
	var clock := Timer.new()
	clock.wait_time = REGENERATION_SECONDS
	clock.autostart = true
	clock.timeout.connect(_regenerate)
	add_child(clock)


## A boon of the stage being played; 0 outside one or when nothing gives it.
static func of(node: Node, boon: String) -> float:
	var boons := node.get_tree().get_first_node_in_group(Groups.SPELL_BOONS) as SpellBoons
	return boons._totals.get(boon, 0.0) if boons != null else 0.0


## The steps of luck with the items, as the server counts them.
static func fortune(node: Node) -> int:
	return roundi(of(node, "fortune"))


## Puts on the player what these spells give, in place of what was there.
func give(spells: Array[SpellData]) -> void:
	_totals.clear()
	for spell in spells:
		for boon in spell.boons:
			_totals[boon] = _totals.get(boon, 0.0) + spell.boons[boon]
	_player.stats.remove_modifier(_modifier)
	_modifier = _player.stats.add_modifier(1.0 + _total("power"), 0.0, 1.0 + _total("haste"))
	_player.stats.protection = _total("protection")
	var reach := _player.get_node_or_null("PickupArea") as Node2D
	if reach != null:
		reach.scale = Vector2.ONE * (1.0 + _total("pickup"))


func _total(boon: String) -> float:
	return _totals.get(boon, 0.0)


func _regenerate() -> void:
	if is_instance_valid(_player) and _total("regeneration") > 0.0:
		_player.heal(_player.base_max_health * NATURAL_REGENERATION * _total("regeneration") * REGENERATION_SECONDS)
