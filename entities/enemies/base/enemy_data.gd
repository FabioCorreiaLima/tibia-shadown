extends GameData
class_name EnemyData

@export var enemy_id: String = ""
@export var sprite_frames: SpriteFrames
@export_range(1.0, 1000000.0, 1.0) var max_health: float = 30.0
@export_range(0.0, 100000.0, 0.1) var max_mana: float = 0.0
@export_range(0.0, 100000.0, 0.1) var mana_regeneration: float = 0.0
@export_range(0.0, 10000.0, 0.1) var movement_speed: float = 35.0
@export_range(0.0, 10000.0, 0.1) var defense: float = 0.0
@export_range(0.0, 5000.0, 1.0) var aggro_range: float = 500.0
@export_range(0.0, 2000.0, 1.0) var attack_range: float = 48.0
@export_range(0.05, 120.0, 0.05) var attack_interval: float = 1.0
@export_range(0.0, 100000.0, 0.1) var experience_reward: float = 1.0
@export var target_group: StringName = Groups.PLAYER
## Element -> share of the blow it doesn't take; below zero it takes more.
@export var resistances: Dictionary[int, float] = {}
@export var spells: Array[SpellData] = []
@export var loot_scene: PackedScene
