extends Node
## The basic attack of each vocation, by itself at the nearest enemy: the knight's
## swing, the paladin's arrow and the bolt of a wand or rod. A stage starts with
## only this. Its element is the one of the weapon, or of the arrow in the bow. Weapon, talents and enchantments raise it like they raise the spells.

const MAX_RANGE := 360.0
## Knight: a sword swing at whatever is close, instead of arrows.
const KNIGHT_REACH := 84.0
const KNIGHT_DAMAGE := 6
const KNIGHT_LOOK := {"cls": "knight"}
## Paladin: the archer, with the arrow drawn for the new sprites.
const PALADIN_ARROW: Texture2D = preload("res://abilities/spells/paladin/effects/arrow.png")
const ARROW_DAMAGE := 10
## Sorcerer and Druid: one bolt from the wand or rod.
const BOLT_DAMAGE := 12
const BULLET_SCENE: PackedScene = preload("res://abilities/projectiles/bullet/bullet.tscn")

@onready var timer: Timer = $Timer

func _ready() -> void:
	match ClassManager.current_class.id:
		"sorcerer", "druid":
			timer.wait_time = 0.8
		"knight":
			timer.wait_time = 0.9
		_:
			timer.wait_time = 0.8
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
		"sorcerer", "druid":
			_shoot_bolt(player, target, foreground)
		_:
			_shoot_arrow(player, target, foreground)

## Sorcerer and Druid: one bolt at the nearest enemy.
func _shoot_bolt(player: Player, target: Node2D, foreground: Node) -> void:
	var element := PlayerInventory.gear.weapon_element()
	var look: Dictionary = SpellLooks.ELEMENT_LOOKS[element]
	var bullet := _launch(player, target, foreground, BOLT_DAMAGE)
	bullet.texture.hide()
	# The sheet points right and the bullet flies toward its own top.
	SpellVisuals.play(bullet, look, look["projectile"], Vector2.ZERO, -PI / 2.0, 0.0, true)
	bullet.hit_sound = "impact_" + CombatSfx.element_name(element)
	CombatSfx.play(player, "cast_" + CombatSfx.element_name(element), player.global_position)


## Paladin: one arrow at the nearest enemy.
func _shoot_arrow(player: Player, target: Node2D, foreground: Node) -> void:
	var arrow := _launch(player, target, foreground, ARROW_DAMAGE)
	arrow.texture.texture = PALADIN_ARROW
	arrow.texture.modulate = Elements.COLORS[PlayerInventory.gear.weapon_element()]
	arrow.texture.scale = Vector2.ONE
	arrow.texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.hit_sound = "arrow_hit"
	CombatSfx.play(player, "bow_release", player.global_position)


func _launch(player: Player, target: Node2D, foreground: Node, damage: float) -> Bullet:
	player.play_attack(target.global_position)
	var bullet := BULLET_SCENE.instantiate() as Bullet
	foreground.add_child(bullet)
	bullet.global_position = player.global_position + Vector2(0, -20)
	bullet.launch(target.global_position - bullet.global_position, damage * player.damage_multiplier, PlayerInventory.gear.weapon_element())
	return bullet


## The Knight swings only when something is within reach, and hits
## everything in front of him in that reach. A weapon with an element colours
## the swing and marks who it hits.
func _knight_swing(player: Player, target: Node2D) -> void:
	var to_target := target.global_position - player.global_position
	if to_target.length() > KNIGHT_REACH:
		return
	player.play_attack(target.global_position)
	CombatSfx.play(player, "sword_swing", player.global_position)
	var hit_any := false
	var facing := to_target.normalized()
	var foreground := get_tree().get_first_node_in_group(Groups.FOREGROUND_LAYER) as Node
	var element := PlayerInventory.gear.weapon_element()
	SpellVisuals.play(foreground, KNIGHT_LOOK, "swing",
		player.global_position + SpellVisuals.CHEST + facing * 18.0, facing.angle()).modulate = Elements.COLORS[element]
	for node in get_tree().get_nodes_in_group(Groups.ENEMY):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var offset := enemy.global_position - player.global_position
		if offset.length() > KNIGHT_REACH or (offset.length() > 12.0 and offset.normalized().dot(facing) < 0.0):
			continue
		var lost := HealthComponent.hit(enemy, KNIGHT_DAMAGE * player.damage_multiplier, element)
		if lost == HealthComponent.CANT_BE_HURT:
			continue
		player.damage_dealt.emit(EntityBase.WEAPON, lost)
		if element != DamageCalculator.Element.PHYSICAL:
			SpellVisuals.land(foreground, SpellLooks.ELEMENT_LOOKS[element], enemy.global_position + SpellVisuals.CHEST)
		if not hit_any:
			hit_any = true
			CombatSfx.play(player, "sword_hit", enemy.global_position)
			if element != DamageCalculator.Element.PHYSICAL:
				CombatSfx.play(player, "impact_" + CombatSfx.element_name(element), enemy.global_position)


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
