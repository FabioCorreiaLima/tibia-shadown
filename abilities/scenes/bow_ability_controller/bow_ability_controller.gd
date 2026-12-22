extends Node
## The basic attack of each vocation, by itself at the nearest enemy. Weapon,
## talents and enchantments raise it like they raise the spells.

const MAX_RANGE := 360.0
## Knight: a sword swing at whatever is close, instead of arrows.
const KNIGHT_REACH := 84.0
const KNIGHT_DAMAGE := 6
const KNIGHT_LOOK := {"cls": "knight"}
## Paladin: the archer, with the arrow drawn for the new sprites.
const PALADIN_ARROW: Texture2D = preload("res://abilities/spells/paladin/effects/arrow.png")
const ARROW_DAMAGE := 5
const ARROW_SPEED := 350.0
## Sorcerer and Druid: damage of each bolt.
const MAGE_DAMAGE := 8
const FIRE_RING := Color(1.0, 0.55, 0.2, 0.9)
const ARROW_SCENE: PackedScene = preload("res://abilities/projectiles/bullet/bullet.tscn")
const MAGE_ICE_SPELL_SCENE: PackedScene = preload(
	"res://entities/player/scenes/mage_ice_spell.tscn"
)

@onready var timer: Timer = $Timer

func _ready() -> void:
	match ClassManager.current_class.id:
		"sorcerer", "druid":
			timer.wait_time = 1.2
		"knight":
			timer.wait_time = 0.9
		_:
			timer.wait_time = 1.0
	timer.timeout.connect(_on_timer_timeout)
	timer.start()

func _on_timer_timeout() -> void:
	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as Player
	if player == null:
		return

	var target := _get_nearest_enemy(player)
	if target == null:
		return

	var foreground := get_tree().get_first_node_in_group(Groups.FOREGROUND_LAYER) as Node
	if foreground == null:
		push_error("Cannot spawn a player attack: foreground_layer group was not found.")
		return

	match ClassManager.current_class.id:
		"knight":
			_knight_swing(player, target)
		"sorcerer":
			_mage_bolts(player, target, foreground, "cast_fire", MageIceSpell.FIRE_SHEET, FIRE_RING)
		"druid":
			_mage_bolts(player, target, foreground, "cast_ice", MageIceSpell.ICE_SHEET, MageIceSpell.RING_ICE)
		_:
			_shoot_arrow(player, target, foreground)

## Sorcerer and Druid: bolts dropped in a cone toward the nearest enemy.
func _mage_bolts(player: Player, target: Node2D, foreground: Node, sound: String, sheet: String, ring: Color) -> void:
	player.play_attack(target.global_position)
	CombatSfx.play(player, sound, player.global_position)
	var direction := target.global_position - player.global_position
	var spacing := maxf(24.0, direction.length() / 4.0)
	var spell := MAGE_ICE_SPELL_SCENE.instantiate() as MageIceSpell
	if spell == null:
		push_error("Could not instantiate the mage's ice spell.")
		return
	spell.configure(_get_mage_ice_pattern(direction, spacing), roundi(MAGE_DAMAGE * player.damage_multiplier), {}, 1.0, 0.0, 0.0, sheet, ring)
	foreground.add_child(spell)
	spell.global_position = player.global_position

## Paladin: one arrow at the nearest enemy.
func _shoot_arrow(player: Player, target: Node2D, foreground: Node) -> void:
	player.play_attack(target.global_position)
	var arrow := ARROW_SCENE.instantiate() as Bullet
	foreground.add_child(arrow)
	var arrow_texture := arrow.get_node_or_null("Visuals/Texture") as Sprite2D
	if arrow_texture != null:
		arrow_texture.texture = PALADIN_ARROW
		arrow_texture.scale = Vector2.ONE
		arrow_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.global_position = player.global_position + Vector2(0, -20)
	arrow.speed = ARROW_SPEED
	arrow.launch(target.global_position - arrow.global_position, ARROW_DAMAGE * player.damage_multiplier)
	arrow.hit_sound = "arrow_hit"
	CombatSfx.play(player, "bow_release", player.global_position)

## The Knight swings only when something is within reach, and hits
## everything in front of him in that reach.
func _knight_swing(player: Player, target: Node2D) -> void:
	var to_target := target.global_position - player.global_position
	if to_target.length() > KNIGHT_REACH:
		return
	player.play_attack(target.global_position)
	CombatSfx.play(player, "sword_swing", player.global_position)
	var hit_any := false
	var facing := to_target.normalized()
	var foreground := get_tree().get_first_node_in_group(Groups.FOREGROUND_LAYER) as Node
	SpellVisuals.play(foreground, KNIGHT_LOOK, "swing",
		player.global_position + Vector2(0, -12) + facing * 18.0, facing.angle())
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var offset := enemy.global_position - player.global_position
		if offset.length() > KNIGHT_REACH or (offset.length() > 12.0 and offset.normalized().dot(facing) < 0.0):
			continue
		if HealthComponent.hit(enemy, KNIGHT_DAMAGE * player.damage_multiplier) and not hit_any:
			hit_any = true
			CombatSfx.play(player, "sword_hit", enemy.global_position)


func _get_mage_ice_pattern(
	direction: Vector2,
	spacing: float
) -> Array[Vector2]:
	var forward := direction.normalized()
	if forward.is_zero_approx():
		forward = Vector2.UP
	var side := Vector2(-forward.y, forward.x)
	var cells: Array[Vector2] = [
		Vector2(0, 1),
		Vector2(-1, 2), Vector2(0, 2), Vector2(1, 2),
		Vector2(-1, 3), Vector2(0, 3), Vector2(1, 3),
		Vector2(-2, 4), Vector2(-1, 4), Vector2(0, 4),
		Vector2(1, 4), Vector2(2, 4)
	]
	var positions: Array[Vector2] = []
	for cell in cells:
		positions.append(side * cell.x * spacing + forward * cell.y * spacing)
	return positions

func _get_nearest_enemy(player: Player) -> Node2D:
	var nearest_enemy: Node2D
	var nearest_distance_squared := MAX_RANGE * MAX_RANGE
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var distance_squared := player.global_position.distance_squared_to(enemy.global_position)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_enemy = enemy
	return nearest_enemy
