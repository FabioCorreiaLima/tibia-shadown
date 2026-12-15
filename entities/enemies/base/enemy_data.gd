extends Resource
class_name EnemyData

@export var enemy_id: String = ""
@export var display_name: String = ""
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
@export var target_group: StringName = &"player"
@export var immune_elements: PackedInt32Array = PackedInt32Array()
@export var spells: Array[SpellData] = []
@export var loot_scene: PackedScene
