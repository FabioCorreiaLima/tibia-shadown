class_name EnemyAttackProfile
extends RefCounted
## How a monster family walks and attacks: reach, cooldown, melee/vine/projectile, the
## animation frame where the hit lands and what its projectile looks like.
## AnimatedEnemy asks this object and only plays the result, so every number
## for a family lives here, in one place.

const BOSS_PROJECTILE_TEXTURE: Texture2D = preload("res://entities/bosses/sprites/boss.png")
const POISON_BALL_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime.png")
const POISON_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/slime2.png")
const SNIPER_ARROW_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/arrow.png")
const DEFAULT_SPEED := 38
## Closer than this, the families that also shoot hit by hand instead.
const CLOSE_RANGE := 48.0
## What each family changes from the defaults below. "small" holds what its
## small monsters change on top.
const FAMILIES := {
	"bushmage": {
		"attack_range": 66.0, "cooldown": 1.2, "close_mode": "vine", "far_mode": "vine", "hit_frame": 3,
		"projectile_scale": 0.32, "projectile_hit_radius": 12.0, "projectile_speed": 170.0,
	},
	"bushsniper": {
		"attack_range": 200.0, "cooldown": 2.0, "hit_frame": 5,
		"projectile_scale": 0.8, "projectile_hit_radius": 3.0, "projectile_speed": 300.0,
	},
	"electricsprite": {
		"attack_range": 240.0, "cooldown": 2.5, "hit_frame": 5, "shared_shot": "spark_orb",
		"projectile_scale": 1.0, "projectile_hit_radius": 12.0, "projectile_speed": 300.0, "projectile_spread": [-0.09, 0.09],
	},
	"firesprite": {
		"attack_range": 220.0, "cooldown": 2.0, "hit_frame": 5, "shared_shot": "fireball",
		"projectile_scale": 1.0, "projectile_hit_radius": 12.0, "projectile_speed": 280.0, "projectile_spread": [-0.24, 0.24],
	},
	"poisonslime": {
		"size": "small", "attack_range": 170.0, "cooldown": 2.2, "hit_frame": 5,
		"projectile_scale": 0.55, "projectile_hit_radius": 5.0, "projectile_speed": 160.0,
		"small": {"size": "tiny", "attack_range": 150.0, "cooldown": 2.6, "hit_frame": 14, "projectile_speed": 190.0, "speed": 34},
	},
	"skeleton": {
		"attack_range": 36.0, "cooldown": 1.8, "close_mode": "melee", "far_mode": "melee", "hit_frame": 6,
	},
	"bossenemy": {
		"size": "huge", "attack_range": 120.0, "cooldown": 1.5, "close_mode": "melee", "hit_frame": 7, "melee_hit_frame": 4,
		"projectile_scale": 0.32, "projectile_hit_radius": 9.0, "projectile_speed": 180.0,
	},
	"darkmage": {
		"attack_range": 190.0, "cooldown": 2.4, "hit_frame": 8, "shared_shot": "fireball",
		"projectile_scale": 1.0, "projectile_hit_radius": 9.0, "projectile_speed": 240.0,
	},
	"skeletonmage": {
		"attack_range": 200.0, "cooldown": 2.2, "hit_frame": 6, "shared_shot": "plasma_projectile",
		"projectile_scale": 1.0, "projectile_hit_radius": 8.0, "projectile_speed": 260.0,
	},
	"cultist": {
		"attack_range": 170.0, "cooldown": 2.6, "hit_frame": 7, "shared_shot": "arcane_missile",
		"projectile_scale": 0.8, "projectile_hit_radius": 7.0, "projectile_speed": 200.0,
	},
	"cursedcultist": {
		"attack_range": 170.0, "cooldown": 2.6, "hit_frame": 7, "shared_shot": "void_projectile",
		"projectile_scale": 0.8, "projectile_hit_radius": 7.0, "projectile_speed": 200.0,
	},
	"vampire": {
		"attack_range": 38.0, "cooldown": 1.6, "close_mode": "melee", "far_mode": "melee", "hit_frame": 7,
	},
	"vampirenoble": {
		"attack_range": 150.0, "cooldown": 2.0, "close_mode": "melee", "hit_frame": 7, "shared_shot": "void_projectile",
		"projectile_scale": 0.9, "projectile_hit_radius": 8.0, "projectile_speed": 220.0,
	},
	"shadowwolf": {
		"size": "small", "attack_range": 40.0, "cooldown": 1.5, "speed": 50,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"skeletonwarrior": {
		"attack_range": 40.0, "cooldown": 1.7, "close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"hornedskeleton": {
		"attack_range": 42.0, "cooldown": 1.8, "close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"skeletonarcher": {
		"attack_range": 210.0, "cooldown": 2.2, "hit_frame": 5,
		"projectile_scale": 0.8, "projectile_hit_radius": 4.0, "projectile_speed": 300.0,
	},
	"reapermage": {
		"attack_range": 200.0, "cooldown": 2.4, "hit_frame": 4, "shared_shot": "void_projectile",
		"projectile_scale": 1.0, "projectile_hit_radius": 8.0, "projectile_speed": 230.0,
	},
	"lich": {
		"attack_range": 200.0, "cooldown": 2.4, "hit_frame": 4, "shared_shot": "plasma_projectile",
		"projectile_scale": 1.2, "projectile_hit_radius": 10.0, "projectile_speed": 230.0,
	},
	"shadowmantis": {
		"size": "large", "attack_range": 46.0, "cooldown": 1.8, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"bonedragon": {
		"size": "huge", "attack_range": 170.0, "cooldown": 2.6, "speed": 32, "hit_frame": 4, "shared_shot": "fireball",
		"projectile_scale": 1.2, "projectile_hit_radius": 12.0, "projectile_speed": 210.0,
	},
	"shadowdragon": {
		"size": "huge", "attack_range": 170.0, "cooldown": 2.6, "speed": 32, "hit_frame": 4, "shared_shot": "fireball",
		"projectile_scale": 1.2, "projectile_hit_radius": 12.0, "projectile_speed": 210.0, "projectile_spread": [-0.2, 0.2],
	},
	"frostbear": {
		"size": "large", "attack_range": 44.0, "cooldown": 1.7, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"frostshaman": {
		"size": "large", "attack_range": 190.0, "cooldown": 2.3, "hit_frame": 4, "shared_shot": "ice_shard",
		"projectile_scale": 1.0, "projectile_hit_radius": 8.0, "projectile_speed": 230.0,
	},
	"orcwarrior": {
		"attack_range": 44.0, "cooldown": 1.7, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"orcarcher": {
		"attack_range": 210.0, "cooldown": 2.2, "hit_frame": 5,
		"projectile_scale": 0.8, "projectile_hit_radius": 4.0, "projectile_speed": 300.0,
	},
	"orcshaman": {
		"attack_range": 190.0, "cooldown": 2.3, "hit_frame": 4, "shared_shot": "fireball",
		"projectile_scale": 1.0, "projectile_hit_radius": 9.0, "projectile_speed": 240.0,
	},
	"fireorcknight": {
		"attack_range": 46.0, "cooldown": 1.7, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"fireorcshaman": {
		"attack_range": 190.0, "cooldown": 2.4, "hit_frame": 4, "shared_shot": "fireball",
		"projectile_scale": 1.0, "projectile_hit_radius": 9.0, "projectile_speed": 240.0, "projectile_spread": [-0.2, 0.2],
	},
	"dwarfsoldier": {
		"size": "small", "attack_range": 42.0, "cooldown": 1.6, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"dwarfwarrior": {
		"size": "small", "attack_range": 42.0, "cooldown": 1.8, "speed": 40,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"forgedwarf": {
		"size": "small", "attack_range": 44.0, "cooldown": 1.9, "speed": 38,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"lavabehemoth": {
		"size": "huge", "attack_range": 50.0, "cooldown": 2.0, "speed": 36,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"abyssdemon": {
		"size": "huge", "attack_range": 50.0, "cooldown": 1.8, "speed": 42,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"dwarfgeomancer": {
		"size": "small", "attack_range": 190.0, "cooldown": 2.3, "hit_frame": 4, "shared_shot": "spark_orb",
		"projectile_scale": 1.0, "projectile_hit_radius": 8.0, "projectile_speed": 240.0,
	},
	"elfraider": {
		"attack_range": 44.0, "cooldown": 1.6, "speed": 44,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"frostelf": {
		"attack_range": 44.0, "cooldown": 1.6, "speed": 44,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"frostlancer": {
		"size": "large", "attack_range": 56.0, "cooldown": 1.9, "speed": 50,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"giantant": {
		"size": "small", "attack_range": 40.0, "cooldown": 1.5, "speed": 46,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"frostrider": {
		"size": "large", "attack_range": 160.0, "cooldown": 2.6, "hit_frame": 4, "shared_shot": "ice_shard",
		"projectile_scale": 1.4, "projectile_hit_radius": 10.0, "projectile_speed": 210.0, "projectile_spread": [-0.2, 0.2],
	},
	"bubbleslime": {
		"size": "small", "attack_range": 160.0, "cooldown": 2.3, "hit_frame": 4, "shared_shot": "ice_shard",
		"projectile_scale": 0.8, "projectile_hit_radius": 8.0, "projectile_speed": 200.0,
	},
	"bloodslime": {
		"attack_range": 170.0, "cooldown": 2.4, "hit_frame": 4, "shared_shot": "fireball",
		"projectile_scale": 1.0, "projectile_hit_radius": 9.0, "projectile_speed": 220.0,
	},
	"knightslime": {
		"attack_range": 42.0, "cooldown": 1.8, "speed": 36,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"stonegolem": {
		"size": "large", "attack_range": 46.0, "cooldown": 2.0, "speed": 34,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"jackal": {
		"size": "small", "attack_range": 40.0, "cooldown": 1.4, "speed": 50,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"fishman": {
		"attack_range": 50.0, "cooldown": 1.6, "speed": 44,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"coralcrab": {
		"size": "small", "attack_range": 42.0, "cooldown": 1.8, "speed": 38,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"tidepriestess": {
		"attack_range": 190.0, "cooldown": 2.3, "hit_frame": 4, "shared_shot": "ice_shard",
		"projectile_scale": 1.2, "projectile_hit_radius": 9.0, "projectile_speed": 230.0,
	},
	"hammerhead": {
		"size": "large", "attack_range": 52.0, "cooldown": 2.0, "speed": 36,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"abyssshark": {
		"size": "large", "attack_range": 46.0, "cooldown": 1.6, "speed": 54,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
	"shadowjackal": {
		"size": "small", "attack_range": 42.0, "cooldown": 1.5, "speed": 52,
		"close_mode": "melee", "far_mode": "melee", "hit_frame": 4,
	},
}

## The families that shoot arrows.
const ARCHERS: Array[String] = ["bushsniper", "skeletonarcher", "orcarcher"]

static var _frames_cache: Dictionary = {}

var family := ""
var small := false
## How close the player must be before the monster starts an attack.
var attack_range := 0.0
## Seconds between two attacks.
var cooldown := 1.0
## How big it stands: one of EnemyFigure.HEIGHTS.
var size := "medium"
## How fast it walks.
var speed := DEFAULT_SPEED
## "melee", "vine" or "projectile", up to CLOSE_RANGE and beyond it.
var close_mode := "projectile"
var far_mode := "projectile"
## The attack animation frame where the hit or the shot happens; melee_hit_frame
## is for a family whose hit by hand has another animation (-1 = the same).
var hit_frame := 0
var melee_hit_frame := -1
## The shared effect sheet of its shot (32 px, drawn pointing right), if any.
var shared_shot := ""
var projectile_scale := 0.35
var projectile_hit_radius := 6.0
var projectile_speed := 230.0
## Extra shots, as angles (radians) from the aimed direction.
var projectile_spread: Array[float] = []


static func for_family(family_name: String, is_small: bool) -> EnemyAttackProfile:
	var p := EnemyAttackProfile.new()
	p.family = family_name
	p.small = is_small
	var numbers: Dictionary = FAMILIES.get(family_name, {})
	p._apply(numbers)
	if is_small:
		p._apply(numbers.get("small", {}))
	return p


func _apply(numbers: Dictionary) -> void:
	for key: String in numbers:
		if key == "projectile_spread":
			projectile_spread.assign(numbers[key])
		elif key != "small":
			set(key, numbers[key])


## True when the player is close enough and the cooldown is over.
func wants_to_attack(distance: float, cooldown_left: float) -> bool:
	return distance <= attack_range and cooldown_left <= 0.0


## "melee", "vine" or "projectile" for a player this far away.
func mode_for(distance: float) -> String:
	return close_mode if distance <= CLOSE_RANGE else far_mode


func impact_frame(mode: String) -> int:
	return melee_hit_frame if mode == "melee" and melee_hit_frame >= 0 else hit_frame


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


## True when the shot art points where it flies.
func projectile_turns() -> bool:
	return not shared_shot.is_empty() or family in ARCHERS


## The flying animation of this family's projectile (shared, built once).
func projectile_frames() -> SpriteFrames:
	if not shared_shot.is_empty():
		var texture := load(SpellVisuals.SHARED_DIR + shared_shot + ".png") as Texture2D
		var side := texture.get_height()
		return _frames(shared_shot, texture, Rect2(0, 0, side, side), Vector2(side, side), int(texture.get_width() / side), PixelEffect.FPS)
	if family in ARCHERS:
		return _frames("sniper_arrow", SNIPER_ARROW_TEXTURE, Rect2(Vector2.ZERO, SNIPER_ARROW_TEXTURE.get_size()), SNIPER_ARROW_TEXTURE.get_size(), 1, 5.0)
	if family == "poisonslime":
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
