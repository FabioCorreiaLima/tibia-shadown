class_name Groups
extends RefCounted
## Nomes dos grupos da cena num lugar só, no lugar das strings escritas à mão.
## Um erro de digitação aqui vira erro de parser, e não uma busca que não acha nada.
## Uso: get_tree().get_first_node_in_group(Groups.PLAYER) ou Groups.first_player(self).

const PLAYER := &"player"
const ENEMY := &"enemy"
const BOSS := &"boss"
const NPC := &"npc"
const ENTITIES_LAYER := &"entities_layer"
const FOREGROUND_LAYER := &"foreground_layer"
const STAGE_CHARGE := &"stage_charge"
const ARENA_TIME_MANAGER := &"arena_time_manager"
const EXPERIENCE_MANAGER := &"experience_manager"
const HUNT_STATISTICS := &"hunt_statistics"
const SPELL_BOONS := &"spell_boons"


static func first_player(from: Node) -> Node2D:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(PLAYER) as Node2D


## Where monsters, shots and drops of a stage live.
static func entities_layer(from: Node) -> Node2D:
	var layer := from.get_tree().get_first_node_in_group(ENTITIES_LAYER) as Node2D
	if layer == null:
		push_error("The scene has no node in the entities_layer group.")
	return layer


static func enemies(from: Node) -> Array[Node]:
	if from == null or not from.is_inside_tree():
		return []
	return from.get_tree().get_nodes_in_group(ENEMY)
