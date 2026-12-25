class_name StageLoot
extends Node
## Shows the drops of a hunt. The server decided them when the player entered
## the stage: the kill and the kind of monster that drop each item, and what the
## boss leaves behind. An item waits for the next monster of its kind; the boss
## brings the ones that never came. The items with "fortune" only fall for who
## has that much luck (SpellBoons).

## How far from the monster the items land. The boss's go around it in a ring,
## so their names can be read.
const SCATTER := 26.0
const BOSS_RING := 52.0

var _drops: Array = []
var _boss_drops: Array = []


func setup(plan: Dictionary) -> void:
	_drops = plan.get("drops", []).duplicate()
	_boss_drops = plan.get("boss", []).duplicate()


func _ready() -> void:
	GameEvents.enemy_died.connect(_on_enemy_died)


func _on_enemy_died(enemy: Node2D, _data: Resource) -> void:
	if enemy == null:
		return
	var is_boss := enemy.is_in_group(Groups.BOSS)
	var monster := StageCreatures.id_of(enemy)
	var fortune := SpellBoons.fortune(self)
	for entry in _drops.duplicate():
		if int(entry.get("kill", 0)) <= GameEvents.stage_kills and int(entry.get("fortune", 0)) <= fortune and (is_boss or str(entry.get("monster", monster)) == monster):
			_drops.erase(entry)
			_drop(entry, enemy.global_position, Vector2.RIGHT.rotated(randf() * TAU) * SCATTER)
	if is_boss:
		for i in _boss_drops.size():
			_drop(_boss_drops[i], enemy.global_position, Vector2.UP.rotated(TAU * i / _boss_drops.size()) * BOSS_RING)
		_boss_drops.clear()


func _drop(entry: Dictionary, at: Vector2, offset: Vector2) -> void:
	var layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node2D
	var item_id := str(entry.get("id", ""))
	if layer == null or not ItemDatabase.has(item_id):
		return
	var drop := LootDrop.new()
	drop.item_id = item_id
	drop.quality = ItemQuality.of(entry)
	layer.add_child(drop)
	var from := layer.to_local(at)
	drop.setup(item_id, int(entry.get("qty", 1)), from, from + offset)
