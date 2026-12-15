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
