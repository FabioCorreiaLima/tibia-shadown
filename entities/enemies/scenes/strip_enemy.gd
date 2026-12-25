class_name StripEnemy
extends StageEnemy
## A monster drawn in one strip of square frames for each movement: the orc,
## the demon and the blood monster. It hurts by touching, whatever it swings.

const FRAME_SIZE := 100
const FRAMES_PER_SECOND := 8.0
const ATTACK_RANGE := 20.0
const LOOPS: Array[StringName] = [&"idle", &"walk"]
## The movements that are not cut short by walking.
const BLOWS: Array[StringName] = [&"hurt", &"attack_01", &"attack_02"]

## The frames of each monster, cut once.
static var _frames: Dictionary[String, SpriteFrames] = {}

@export var idle_strip: Texture2D
@export var walk_strip: Texture2D
@export var attack_01_strip: Texture2D
@export var attack_02_strip: Texture2D
@export var hurt_strip: Texture2D
@export var death_strip: Texture2D
@export var max_health := 10.0
@export var max_speed := 40
@export var acceleration := 5.0
@export_range(0.0, 1.0) var drop_percent := 0.35

@onready var sprite: AnimatedSprite2D = $Visuals/Texture

var _next_blow := &"attack_01"


func _ready() -> void:
	super._ready()
	_set_life(max_health)
	velocity_component.max_speed = max_speed
	velocity_component.acceleration = acceleration
	($VialDropComponent as VialDropComponent).drop_percent = drop_percent
	_stand(sprite, _cut_frames(), &"idle", "small")
	health_component.health_decreased.connect(sprite.play.bind(&"hurt"))


func _physics_process(_delta: float) -> void:
	_walk_to_player()
	if absf(velocity_component.velocity.x) > 0.1:
		visuals.scale.x = -signf(velocity_component.velocity.x)
	if sprite.animation in BLOWS and sprite.is_playing():
		return
	var target := _find_target()
	if target != null and global_position.distance_to(target.global_position) <= ATTACK_RANGE:
		sprite.play(_next_blow)
		_next_blow = &"attack_02" if _next_blow == &"attack_01" else &"attack_01"
		return
	var walk := &"walk" if velocity_component.velocity.length() > 1.0 else &"idle"
	if sprite.animation != walk:
		sprite.play(walk)


func _cut_frames() -> SpriteFrames:
	if not _frames.has(scene_file_path):
		var frames := SpriteFrames.new()
		frames.remove_animation(&"default")
		_add_strip(frames, &"idle", idle_strip)
		_add_strip(frames, &"walk", walk_strip)
		_add_strip(frames, &"attack_01", attack_01_strip)
		_add_strip(frames, &"attack_02", attack_02_strip)
		_add_strip(frames, &"hurt", hurt_strip)
		_add_strip(frames, &"death", death_strip)
		_frames[scene_file_path] = frames
	return _frames[scene_file_path]


static func _add_strip(frames: SpriteFrames, animation: StringName, strip: Texture2D) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, FRAMES_PER_SECOND)
	frames.set_animation_loop(animation, animation in LOOPS)
	for index in strip.get_width() / FRAME_SIZE:
		var frame := AtlasTexture.new()
		frame.atlas = strip
		frame.region = Rect2(index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(animation, frame)
