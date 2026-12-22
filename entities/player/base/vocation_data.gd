extends GameData
class_name VocationData

@export var vocation_id: String = ""
@export var sprite_frames: SpriteFrames
@export var texture: Texture2D
@export var texture_region: Rect2 = Rect2()
@export_range(1.0, 100000.0, 1.0) var max_health: float = 100.0
@export_range(0.0, 100000.0, 1.0) var max_mana: float = 100.0
@export_range(0.0, 10000.0, 0.1) var mana_regeneration: float = 1.0
@export_range(0.0, 10000.0, 0.1) var movement_speed: float = 80.0
@export_range(0.0, 10000.0, 0.1) var defense: float = 0.0
@export var spells: Array[SpellData] = []

## Each level after the first adds this share of the vocation's own life, so a
## character keeps up with the blows of the bosses of the higher stages.
const HEALTH_PER_LEVEL := 0.01


func health_at(level: int) -> float:
	return roundf(max_health * (1.0 + HEALTH_PER_LEVEL * maxi(level - 1, 0)))
