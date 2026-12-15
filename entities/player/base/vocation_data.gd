extends Resource
class_name VocationData

@export var vocation_id: String = ""
@export var display_name: String = ""
@export var sprite_frames: SpriteFrames
@export var texture: Texture2D
@export var texture_region: Rect2 = Rect2()
@export_range(1.0, 100000.0, 1.0) var max_health: float = 100.0
@export_range(0.0, 100000.0, 1.0) var max_mana: float = 100.0
@export_range(0.0, 10000.0, 0.1) var mana_regeneration: float = 1.0
@export_range(0.0, 10000.0, 0.1) var movement_speed: float = 80.0
@export_range(0.0, 10000.0, 0.1) var defense: float = 0.0
@export var spells: Array[SpellData] = []
