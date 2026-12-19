class_name EnemyAttackProfile
extends RefCounted
## How a monster family attacks: reach, cooldown, melee/vine/projectile, the
## animation frame where the hit lands and what its projectile looks like.
## AnimatedEnemy asks this object and only plays the result, so every number
## for a family lives here, in one place.

const BOSS_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/bosses/sprites/boss.png")
const ELECTRIC_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/electricsprite.png")
const FIRE_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/firesprite.png")
const POISON_BALL_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime.png")
const POISON_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime2.png")
const SNIPER_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/arrow.png")
const DEFAULT_SPRITE_Y := -25.0

static var _frames_cache: Dictionary = {}

var family := ""
var small := false
## How close the player must be before the monster starts an attack.
var attack_range := 0.0
## Seconds between two attacks.
var cooldown := 1.0
## Where the sprite sits above the monster's feet.
var sprite_y := DEFAULT_SPRITE_Y
var projectile_scale := 0.35
var projectile_hit_radius := 6.0
var projectile_speed := 230.0
## Extra shots, as angles (radians) from the aimed direction.
var projectile_spread: Array[float] = []


static func for_family(family_name: String, is_small: bool) -> EnemyAttackProfile:
	var p := EnemyAttackProfile.new()
	p.family = family_name
	p.small = is_small
	match family_name:
		"bushmage":
			p.attack_range = 66.0
			p.cooldown = 1.2
			p.sprite_y = -6.0
			p.projectile_scale = 0.32
			p.projectile_hit_radius = 12.0
			p.projectile_speed = 170.0
		"bushsniper":
			p.attack_range = 200.0
			p.cooldown = 2.0
			p.sprite_y = -18.0
			p.projectile_scale = 0.8
			p.projectile_hit_radius = 3.0
			p.projectile_speed = 300.0
		"electricsprite":
			p.attack_range = 240.0
			p.cooldown = 2.5
			p.projectile_scale = 0.42
			p.projectile_hit_radius = 12.0
			p.projectile_speed = 300.0
			p.projectile_spread = [-0.09, 0.09]
		"firesprite":
			p.attack_range = 220.0
			p.cooldown = 2.0
			p.projectile_scale = 0.42
			p.projectile_hit_radius = 12.0
			p.projectile_speed = 280.0
			p.projectile_spread = [-0.24, 0.24]
		"poisonslime":
			p.attack_range = 150.0 if is_small else 170.0
			p.cooldown = 2.6 if is_small else 2.2
			p.sprite_y = -19.0
			p.projectile_scale = 0.55
			p.projectile_hit_radius = 5.0
			p.projectile_speed = 190.0 if is_small else 160.0
		"skeleton":
			p.attack_range = 36.0
			p.cooldown = 1.8
			p.sprite_y = -17.0
		"bossenemy":
			p.attack_range = 120.0
			p.cooldown = 1.5
			p.projectile_scale = 0.32
			p.projectile_hit_radius = 9.0
			p.projectile_speed = 180.0
	return p


## True when the player is close enough and the cooldown is over.
func wants_to_attack(distance: float, cooldown_left: float) -> bool:
	return distance <= attack_range and cooldown_left <= 0.0


## "melee", "vine" or "projectile" for a player this far away.
func mode_for(distance: float) -> String:
	match family:
		"bushmage":
			return "vine"
		"skeleton":
			return "melee"
		"bossenemy":
			return "melee" if distance <= 48.0 else "projectile"
	return "projectile"


## The attack animation frame where the hit or the shot happens.
func impact_frame(mode: String) -> int:
	match family:
		"bushmage":
			return 3
		"bushsniper", "electricsprite", "firesprite":
			return 5
		"poisonslime":
			return 14 if small else 5
		"skeleton":
			return 6
		"bossenemy":
			return 4 if mode == "melee" else 7
	return 0


## The animation to play for an attack facing this way ("down", "left"...).
func attack_animation(mode: String, facing: String) -> String:
	if family == "bossenemy" and mode == "projectile":
		return "cast" + facing
	return ("small" if small else "") + "attack" + facing


## Every direction a shot goes, the aimed one first.
func shot_directions(direction: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [direction]
	for angle in projectile_spread:
		out.append(direction.rotated(angle))
	return out


## The flying animation of this family's projectile (shared, built once).
func projectile_frames() -> SpriteFrames:
	match family:
		"bushsniper":
			return _frames("sniper_arrow", SNIPER_ARROW_TEXTURE, Rect2(Vector2.ZERO, SNIPER_ARROW_TEXTURE.get_size()), SNIPER_ARROW_TEXTURE.get_size(), 1, 5.0)
		"electricsprite":
			return _frames("electric_orb", ELECTRIC_PROJECTILE_TEXTURE, Rect2(0, 1152, 128, 128), Vector2(128, 128), 4, 5.0)
		"firesprite":
			return _frames("fire_orb", FIRE_PROJECTILE_TEXTURE, Rect2(0, 1152, 128, 128), Vector2(128, 128), 5, 5.0)
		"poisonslime":
			if small:
				return _frames("poison_arrow", POISON_ARROW_TEXTURE, Rect2(0, 384, 48, 48), Vector2(48, 48), 1, 5.0)
			return _frames("poison_ball", POISON_BALL_TEXTURE, Rect2(0, 240, 48, 48), Vector2(48, 48), 1, 5.0)
	return _frames("boss_projectile", BOSS_PROJECTILE_TEXTURE, Rect2(0, 192, 64, 64), Vector2(64, 64), 5, 10.0)


static func _frames(cache_key: String, texture: Texture2D, first_region: Rect2, frame_size: Vector2, frame_count: int, frames_per_second: float) -> SpriteFrames:
	if _frames_cache.has(cache_key):
		return _frames_cache[cache_key] as SpriteFrames
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("projectile")
	frames.set_animation_speed("projectile", frames_per_second)
	frames.set_animation_loop("projectile", true)
	for index in range(frame_count):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(first_region.position + Vector2(index * frame_size.x, 0.0), frame_size)
		frames.add_frame("projectile", frame)
	_frames_cache[cache_key] = frames
	return frames
