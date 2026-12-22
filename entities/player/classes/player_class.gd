extends Resource
class_name PlayerClass

@export var id: String
@export var max_level: int = 10
@export var experience_cost: int = 10
@export var texture_path: String = ''
@export var texture_region: Rect2 = Rect2()
@export var walk_texture_path: String = ''
@export var attack_texture_path: String = ''
@export var sprite_frames_path: String = ''
@export var vocation_data: VocationData
@export var max_health: float = 10.0
@export var move_speed: int = 90
@export var title: String
@export_multiline var description: String


## The class's picture for cards and lists, or null when it has none.
func portrait() -> Texture2D:
	var texture := load(texture_path) as Texture2D
	if texture == null or texture_region.size == Vector2.ZERO:
		return texture
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = texture_region
	return atlas
