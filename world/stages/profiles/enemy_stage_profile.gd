extends Resource
class_name EnemyStageProfile

@export var id: String
@export var title: String
@export_multiline var description: String
@export var enemy_profile_ids: PackedStringArray
## True when the monsters with a scene of their own (StageCreatures.CLASSIC) live here too.
@export var with_classics := false
