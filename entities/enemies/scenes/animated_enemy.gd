extends EnemyBase
class_name AnimatedEnemy

const FRAME_SIZE := 100
const ATTACK_RANGE := 20.0
const ENEMY_GROUND_ATTACK_SCENE: PackedScene = preload(
	"res://entities/enemies/scenes/enemy_ground_attack.tscn"
)
const ENEMY_PROJECTILE_SCENE: PackedScene = preload(
	"res://entities/enemies/scenes/enemy_attack_projectile.tscn"
)
const BOSS_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/bosses/sprites/boss.png")
const ELECTRIC_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/electricsprite.png")
const FIRE_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/firesprite.png")
const POISON_BALL_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime.png")
const POISON_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime2.png")
const SNIPER_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/arrow.png")

static var _sprite_frames_cache: Dictionary = {}
static var _projectile_frames_cache: Dictionary = {}

@export var idle_strip: Texture2D
@export var walk_strip: Texture2D
@export var attack_01_strip: Texture2D
@export var attack_02_strip: Texture2D
@export var hurt_strip: Texture2D
@export var death_strip: Texture2D
@export var imported_sprite_frames: SpriteFrames
@export var max_health: float = 10.0
@export var max_speed: int = 40
@export var acceleration: float = 5.0
@export_range(0.0, 1.0) var drop_percent: float = 0.35

@onready var health_component: HealthComponent = $HealthComponent
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var vial_drop_component: VialDropComponent = $VialDropComponent
@onready var hurtbox_component: HurtboxComponent = $HurtboxComponent
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent
@onready var visuals: Node2D = $Visuals
@onready var sprite: AnimatedSprite2D = $Visuals/Texture

var _next_attack_is_primary := true
var _imported_small := false
var _facing_direction := "down"
var _imported_tint := Color.WHITE
var _imported_visual_scale := 1.0
var _imported_sprite_y := -25.0
var _imported_family := ""
var _attack_range := 0.0
var _attack_cooldown := 1.0
var _attack_cooldown_remaining := 0.0
var _attack_damage := 1
var _attack_duration := 0.0
var _attack_impact_time := 0.0
var _attack_elapsed := 0.0
var _attack_active := false
var _attack_applied := false
var _attack_mode := "projectile"
var _attack_animation := ""
var _hit_flash_remaining := 0.0
var _attack_impact_frame := 0

func _ready() -> void:
	super._ready()
	# Danger levels make every monster of the run tougher and hit harder.
	max_health *= ApiClient.danger_health_multiplier()
	_attack_damage = maxi(_attack_damage, ceili(_attack_damage * ApiClient.danger_damage_multiplier()))
	health_component.max_health = max_health
	health_component.current_health = max_health
	velocity_component.max_speed = max_speed
	velocity_component.acceleration = acceleration
	vial_drop_component.drop_percent = drop_percent

	if imported_sprite_frames != null:
		visuals.scale = Vector2.ONE * _imported_visual_scale
		sprite.sprite_frames = imported_sprite_frames
		sprite.modulate = _imported_tint
		sprite.position.y = _imported_sprite_y
		var idle_animation := "smallidledown" if _imported_small else "idledown"
		sprite.play(idle_animation)
		_attack_cooldown_remaining = _attack_cooldown * 0.5
	else:
		sprite.sprite_frames = _get_sprite_frames()
		sprite.play("walk")
	hurtbox_component.hit.connect(on_hit)
	health_component.health_decreased.connect(on_health_decreased)

func _process(_delta: float) -> void:
	if imported_sprite_frames != null:
		_process_imported_enemy(_delta)
		return

	velocity_component.accelerate_to_player()
	velocity_component.move(self)

	if abs(velocity_component.velocity.x) > 0.1:
		visuals.scale.x = -sign(velocity_component.velocity.x)

	if _play_combat_animation():
		return

	var next_animation := "walk" if velocity_component.velocity.length() > 1.0 else "idle"
	if sprite.animation != next_animation:
		sprite.play(next_animation)

func on_hit() -> void:
	hit_random_audio_player.play_random()

func on_health_decreased() -> void:
	if imported_sprite_frames == null:
		sprite.play("hurt")
		return
	var hit_animation := "hitflash" + _facing_direction
	if _imported_small and sprite.sprite_frames.has_animation("small" + hit_animation):
		hit_animation = "small" + hit_animation
	if sprite.sprite_frames.has_animation(hit_animation):
		_hit_flash_remaining = minf(
			float(sprite.sprite_frames.get_frame_count(hit_animation))
				/ maxf(sprite.sprite_frames.get_animation_speed(hit_animation), 1.0),
			0.35
		)
		sprite.play(hit_animation)

func configure_imported_profile(profile: Dictionary, frames: SpriteFrames) -> void:
	imported_sprite_frames = frames
	var roster_health := float(profile.get("max_hp", 100.0))
	max_health = clampf(roster_health / 20.0, 3.0, 80.0)
	max_speed = 38 if not bool(profile.get("boss", false)) else 28
	_imported_small = bool(profile.get("small", false))
	var family := str(profile.get("family", ""))
	if _imported_small and family == "poisonslime":
		max_speed = 34
	_imported_tint = Color(str(profile.get("tint", "#FFFFFF")))
	_imported_visual_scale = 1.35 if bool(profile.get("boss", false)) else (0.7 if _imported_small else 1.0)
	_imported_family = str(profile.get("family", ""))
	_attack_damage = clampi(
		ceili(float(profile.get("projectile_damage", 10)) / 30.0),
		1,
		3
	)
	if _imported_family in ["electricsprite", "firesprite"]:
		_attack_damage = maxi(_attack_damage, 2)
	_configure_imported_attack()
	match family:
		"skeleton":
			_imported_sprite_y = -17.0
		"poisonslime":
			_imported_sprite_y = -19.0
		"bushsniper":
			_imported_sprite_y = -18.0
		"bushmage":
			_imported_sprite_y = -6.0
	name = str(profile.get("name", "ImportedEnemy")).replace(" ", "")

func _configure_imported_attack() -> void:
	match _imported_family:
		"bushmage":
			_attack_range = 66.0
			_attack_cooldown = 1.2
		"bushsniper":
			_attack_range = 200.0
			_attack_cooldown = 2.0
		"electricsprite":
			_attack_range = 240.0
			_attack_cooldown = 2.5
		"firesprite":
			_attack_range = 220.0
			_attack_cooldown = 2.0
		"poisonslime":
			_attack_range = 170.0 if not _imported_small else 150.0
			_attack_cooldown = 2.2 if not _imported_small else 2.6
		"skeleton":
			_attack_range = 36.0
			_attack_cooldown = 1.8
		"bossenemy":
			_attack_range = 120.0
			_attack_cooldown = 1.5

func _play_combat_animation() -> bool:
	if sprite.animation == "hurt" and sprite.is_playing():
		return true
	if sprite.animation in ["attack_01", "attack_02"] and sprite.is_playing():
		return true

	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	if player == null or global_position.distance_to(player.global_position) > ATTACK_RANGE:
		return false

	var animation_name := "attack_01" if _next_attack_is_primary else "attack_02"
	_next_attack_is_primary = not _next_attack_is_primary
	sprite.play(animation_name)
	return true

func _process_imported_enemy(delta: float) -> void:
	_attack_cooldown_remaining = maxf(_attack_cooldown_remaining - delta, 0.0)
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
		if _hit_flash_remaining > 0.0:
			return
		_attack_active = false

	if _attack_active:
		velocity_component.decelerate()
		velocity_component.move(self)
		_attack_elapsed += delta
		if not _attack_applied and _attack_elapsed >= _attack_impact_time:
			_apply_imported_attack()
			_attack_applied = true
		if _attack_elapsed >= _attack_duration:
			_attack_active = false
		return

	velocity_component.accelerate_to_player()
	velocity_component.move(self)
	if absf(velocity_component.velocity.x) > absf(velocity_component.velocity.y):
		if absf(velocity_component.velocity.x) > 0.1:
			_facing_direction = "right" if velocity_component.velocity.x >= 0.0 else "left"
	elif absf(velocity_component.velocity.y) > 0.1:
		_facing_direction = "down" if velocity_component.velocity.y >= 0.0 else "up"

	var prefix := "small" if _imported_small else ""

	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	if player != null:
		var distance := global_position.distance_to(player.global_position)
		if distance <= _attack_range and _attack_cooldown_remaining <= 0.0:
			_start_imported_attack(player, prefix)
			return

	var moving := velocity_component.velocity.length() > 1.0
	var animation_name := prefix + ("walk" if moving else "idle") + _facing_direction
	if sprite.sprite_frames.has_animation(animation_name) and sprite.animation != animation_name:
		sprite.play(animation_name)

func _start_imported_attack(player: Node2D, prefix: String) -> void:
	_facing_direction = _direction_suffix(player.global_position - global_position)
	var distance := global_position.distance_to(player.global_position)
	_attack_mode = _get_attack_mode(distance)
	_attack_animation = prefix + "attack" + _facing_direction
	if _imported_family == "bossenemy" and _attack_mode == "projectile":
		_attack_animation = "cast" + _facing_direction
	if not sprite.sprite_frames.has_animation(_attack_animation):
		return

	sprite.play(_attack_animation)
	_attack_active = true
	_attack_applied = false
	_attack_elapsed = 0.0
	_attack_cooldown_remaining = _attack_cooldown
	var frame_count := sprite.sprite_frames.get_frame_count(_attack_animation)
	var animation_speed := sprite.sprite_frames.get_animation_speed(_attack_animation)
	_attack_duration = float(frame_count) / maxf(animation_speed, 1.0)
	_attack_impact_frame = mini(_get_attack_impact_frame(), frame_count - 1)
	_attack_impact_time = float(_attack_impact_frame) / maxf(animation_speed, 1.0)

func _get_attack_impact_frame() -> int:
	match _imported_family:
		"bushmage":
			return 3
		"bushsniper", "electricsprite", "firesprite":
			return 5
		"poisonslime":
			return 14 if _imported_small else 5
		"skeleton":
			return 6
		"bossenemy":
			return 4 if _attack_mode == "melee" else 7
	return 0

func _get_attack_mode(distance: float) -> String:
	match _imported_family:
		"bushmage":
			return "vine"
		"skeleton":
			return "melee"
		"bossenemy":
			return "melee" if distance <= 48.0 else "projectile"
	return "projectile"

func _apply_imported_attack() -> void:
	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if _attack_mode == "melee":
		if distance <= _attack_range:
			var health_component := player.get_node_or_null("HealthComponent") as HealthComponent
			if health_component == null:
				push_error("Imported enemy attack found a player without a HealthComponent.")
				return
			health_component.damage(_attack_damage)
		return

	var direction := (player.global_position - global_position).normalized()
	if _attack_mode == "vine":
		_spawn_vine_attack(direction)
		return
	_spawn_imported_projectile(direction)

func _spawn_vine_attack(direction: Vector2) -> void:
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot spawn a vine attack: entities_layer group was not found.")
		return
	var vine := ENEMY_GROUND_ATTACK_SCENE.instantiate() as EnemyGroundAttack
	if vine == null:
		push_error("Could not create a bush mage vine attack.")
		return
	vine.configure(direction, _attack_damage, _imported_tint)
	entities_layer.add_child(vine)
	vine.global_position = global_position

func _spawn_imported_projectile(direction: Vector2) -> void:
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot fire an imported enemy attack: entities_layer group was not found.")
		return

	var directions: Array[Vector2] = [direction]
	var visual_scale := 0.35
	var hit_radius := 6.0
	var projectile_speed := 230.0
	match _imported_family:
		"bushmage":
			visual_scale = 0.32
			hit_radius = 12.0
			projectile_speed = 170.0
		"bushsniper":
			visual_scale = 0.8
			hit_radius = 3.0
			projectile_speed = 300.0
		"electricsprite":
			visual_scale = 0.42
			hit_radius = 12.0
			projectile_speed = 300.0
			directions.append(direction.rotated(-0.09))
			directions.append(direction.rotated(0.09))
		"firesprite":
			visual_scale = 0.42
			hit_radius = 12.0
			projectile_speed = 280.0
			directions.append(direction.rotated(-0.24))
			directions.append(direction.rotated(0.24))
		"poisonslime":
			visual_scale = 0.55
			hit_radius = 5.0
			projectile_speed = 190.0 if _imported_small else 160.0
		"bossenemy":
			visual_scale = 0.32
			hit_radius = 9.0
			projectile_speed = 180.0

	for index in range(directions.size()):
		var projectile := ENEMY_PROJECTILE_SCENE.instantiate() as EnemyAttackProjectile
		if projectile == null:
			push_error("Could not instantiate an imported enemy attack projectile.")
			continue
		projectile.configure(
			directions[index],
			_attack_damage,
			_get_imported_projectile_frames(),
			_imported_tint,
			visual_scale,
			hit_radius,
			projectile_speed
		)
		entities_layer.add_child(projectile)
		var side_offset := float(index - (directions.size() - 1) / 2) * 10.0
		projectile.global_position = (
			global_position
			+ direction * 14.0
			+ direction.orthogonal() * side_offset
		)

func _get_imported_projectile_frames() -> SpriteFrames:
	match _imported_family:
		"bushsniper":
			return _make_projectile_frames(
				"sniper_arrow",
				SNIPER_ARROW_TEXTURE,
				Rect2(Vector2.ZERO, SNIPER_ARROW_TEXTURE.get_size()),
				SNIPER_ARROW_TEXTURE.get_size(),
				1,
				5.0
			)
		"electricsprite":
			return _make_projectile_frames(
				"electric_orb",
				ELECTRIC_PROJECTILE_TEXTURE,
				Rect2(0, 1152, 128, 128),
				Vector2(128, 128),
				4,
				5.0
			)
		"firesprite":
			return _make_projectile_frames(
				"fire_orb",
				FIRE_PROJECTILE_TEXTURE,
				Rect2(0, 1152, 128, 128),
				Vector2(128, 128),
				5,
				5.0
			)
		"poisonslime":
			if _imported_small:
				return _make_projectile_frames(
					"poison_arrow",
					POISON_ARROW_TEXTURE,
					Rect2(0, 384, 48, 48),
					Vector2(48, 48),
					1,
					5.0
				)
			return _make_projectile_frames(
				"poison_ball",
				POISON_BALL_TEXTURE,
				Rect2(0, 240, 48, 48),
				Vector2(48, 48),
				1,
				5.0
			)
	return _make_projectile_frames(
		"boss_projectile",
		BOSS_PROJECTILE_TEXTURE,
		Rect2(0, 192, 64, 64),
		Vector2(64, 64),
		5,
		10.0
	)

func _make_projectile_frames(
	cache_key: String,
	texture: Texture2D,
	first_region: Rect2,
	frame_size: Vector2,
	frame_count: int,
	frames_per_second: float
) -> SpriteFrames:
	if _projectile_frames_cache.has(cache_key):
		return _projectile_frames_cache[cache_key] as SpriteFrames

	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("projectile")
	frames.set_animation_speed("projectile", frames_per_second)
	frames.set_animation_loop("projectile", true)
	for index in range(frame_count):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(
			first_region.position + Vector2(index * frame_size.x, 0.0),
			frame_size
		)
		frames.add_frame("projectile", frame)
	_projectile_frames_cache[cache_key] = frames
	return frames

func _direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"

func _get_sprite_frames() -> SpriteFrames:
	var strips: Array[Texture2D] = [
		idle_strip,
		walk_strip,
		attack_01_strip,
		attack_02_strip,
		hurt_strip,
		death_strip
	]
	for strip in strips:
		if strip == null:
			push_error("%s is missing an animation strip." % name)
			return SpriteFrames.new()

	var cache_key := "|".join([
		idle_strip.resource_path,
		walk_strip.resource_path,
		attack_01_strip.resource_path,
		attack_02_strip.resource_path,
		hurt_strip.resource_path,
		death_strip.resource_path
	])
	if _sprite_frames_cache.has(cache_key):
		return _sprite_frames_cache[cache_key] as SpriteFrames

	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", idle_strip, true)
	_add_animation(frames, "walk", walk_strip, true)
	_add_animation(frames, "attack_01", attack_01_strip, false)
	_add_animation(frames, "attack_02", attack_02_strip, false)
	_add_animation(frames, "hurt", hurt_strip, false)
	_add_animation(frames, "death", death_strip, false)

	_sprite_frames_cache[cache_key] = frames
	return frames

func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	strip: Texture2D,
	loops: bool
) -> void:
	if strip.get_width() % FRAME_SIZE != 0:
		push_error("%s sprite strip width must be divisible by %d." % [animation_name, FRAME_SIZE])
		return

	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, 8.0)
	frames.set_animation_loop(animation_name, loops)

	var frame_count := int(strip.get_width() / FRAME_SIZE)
	for frame_index in range(frame_count):
		var frame := AtlasTexture.new()
		frame.atlas = strip
		frame.region = Rect2(frame_index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(animation_name, frame)
