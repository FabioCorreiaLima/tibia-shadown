extends PlayerBase
class_name Player

@export var arena_time_manager: ArenaTimeManager
@export var hurtbox_area: Area2D
@export var town_mode: bool = false

@onready var player_texture: PlayerTexture = %PlayerTexture
@onready var damage_interval_timer = $DamageIntervalTimer as Timer
@onready var health_component = $HealthComponent as HealthComponent
@onready var abilities = $Abilities
@onready var animation_player = $AnimationPlayer
@onready var visuals = $Visuals
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var dash_component: DashComponent = $DashComponent 
@onready var mobile_controls: MobileControls = $MobileControls
@onready var animation_controller: PlayerAnimationController = get_node_or_null("PlayerAnimationController") as PlayerAnimationController
@onready var combat_handler: PlayerCombatHandler = get_node_or_null("PlayerCombatHandler") as PlayerCombatHandler
@onready var input_handler: PlayerInputHandler = get_node_or_null("PlayerInputHandler") as PlayerInputHandler

var number_colliding_bodies: int = 0
var base_speed = 0
var _is_attacking := false
var _is_hurt := false
var _facing_direction := "down"

func _ready() -> void:
	super._ready()
	control_movement = false
	var player_class := ClassManager.current_class
	var vocation := player_class.vocation_data
	if vocation != null:
		apply_vocation(vocation)
	if vocation != null and vocation.sprite_frames != null:
		player_texture.sprite_frames = vocation.sprite_frames
	elif player_class.sprite_frames_path.is_empty():
		player_texture.set_player_skin(
			player_class.texture_path,
			player_class.texture_region,
			player_class.walk_texture_path,
			player_class.attack_texture_path
		)
	else:
		player_texture.set_sprite_frames_resource(player_class.sprite_frames_path)
	health_component.max_health = player_class.max_health
	if vocation != null:
		health_component.max_health = vocation.max_health
		velocity_component.max_speed = int(round(vocation.movement_speed))
		base_movement_speed = vocation.movement_speed
	else:
		velocity_component.max_speed = player_class.move_speed
	_apply_equipment_bonuses()
	_apply_talent_bonuses()
	health_component.current_health = health_component.max_health
	player_texture.animation_finished.connect(_on_player_animation_finished)
	mobile_controls.set_pause_button_visible(!town_mode)
	
	health_bar.visible = !town_mode
	if not town_mode:
		arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)
		
	
	base_speed = velocity_component.max_speed
	
	hurtbox_area.body_entered.connect(on_body_entered)
	hurtbox_area.body_exited.connect(on_body_exited)
	damage_interval_timer.timeout.connect(on_damage_interval_timer_timeout)
	health_component.health_decreased.connect(on_health_decreased)
	health_component.health_changed.connect(on_health_changed)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	health_bar.set_value(health_component.get_health_percent())
	
func _process(delta: float) -> void:
	var movement_vector = get_movement_vector()
	var direction = movement_vector.normalized()

	velocity_component.accelerate_in_direction(
		direction, dash_component.speed, dash_component.acceleration
	) if dash_component.dashing else velocity_component.accelerate_in_direction(direction) 
	
	velocity_component.move(self)
	play_animation(velocity_component.velocity)

func play_animation(direction: Vector2) -> void:
	if animation_controller != null:
		animation_controller.play_animation(direction, int(velocity_component.max_speed))
		return
	if not dash_component.dashing:
		if not _is_attacking and not _is_hurt:
			var is_moving := direction.length_squared() > 4.0
			var animation_name: String
			if player_texture.has_directional_animations():
				if is_moving:
					_facing_direction = _get_direction_suffix(direction)
				animation_name = ("walk" if is_moving else "idle") + _facing_direction
				animation_player.stop()
			else:
				animation_name = "walk" if is_moving else "idle"
			player_texture.speed_scale = clampf(
				direction.length() / maxf(float(velocity_component.max_speed), 1.0), 0.7, 1.35
			) if is_moving else 1.0
			if player_texture.animation != animation_name or not player_texture.is_playing():
				if player_texture.sprite_frames.has_animation(animation_name):
					player_texture.play(animation_name)
			if not player_texture.has_directional_animations() \
			and (animation_player.current_animation != animation_name or not animation_player.is_playing()):
				animation_player.play(animation_name)
	
	if player_texture.has_directional_animations():
		visuals.scale = Vector2.ONE
	else:
		var move_sign: float = sign(direction.x)
		if move_sign != 0:
			visuals.scale = Vector2(move_sign, 1)

func play_attack(target_position: Vector2) -> void:
	if animation_controller != null:
		animation_controller.play_attack(target_position)
		return
	var target_direction := target_position - global_position
	var attack_animation := "attack"
	if player_texture.has_directional_animations():
		_facing_direction = _get_direction_suffix(target_direction)
		attack_animation += _facing_direction
	if not player_texture.sprite_frames.has_animation(attack_animation):
		return

	if not player_texture.has_directional_animations():
		var direction_x: float = sign(target_direction.x)
		if direction_x != 0:
			visuals.scale = Vector2(direction_x, 1)
	_is_attacking = true
	animation_player.stop()
	player_texture.position = Vector2.ZERO
	player_texture.rotation = 0.0
	player_texture.scale = Vector2.ONE
	player_texture.speed_scale = 1.0
	player_texture.play(attack_animation)

func _on_player_animation_finished() -> void:
	if animation_controller != null and animation_controller.is_inside_tree():
		return
	if player_texture.animation.begins_with("attack"):
		_is_attacking = false
	elif player_texture.animation.begins_with("hitflash"):
		_is_hurt = false

func _play_hurt() -> void:
	if animation_controller != null:
		animation_controller.play_hurt()
		return
	var flash := create_tween()
	visuals.modulate = Color(1.0, 0.45, 0.45)
	flash.tween_property(visuals, "modulate", Color.WHITE, 0.25)
	if _is_attacking or not player_texture.has_directional_animations():
		return
	var hurt_animation := "hitflash" + _facing_direction
	if player_texture.sprite_frames.has_animation(hurt_animation):
		_is_hurt = true
		player_texture.speed_scale = 1.0
		player_texture.play(hurt_animation)

func _get_direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"

func get_movement_vector() -> Vector2:
	if input_handler != null:
		return input_handler.get_movement_vector()
	var x_movement = Input.get_action_strength('move_right') - Input.get_action_strength('move_left')
	var y_movement = Input.get_action_strength('move_down') - Input.get_action_strength('move_up')
	
	return Vector2(x_movement, y_movement) + mobile_controls.get_movement_vector()

func check_deal_damage() -> void:
	if combat_handler != null:
		combat_handler.check_deal_damage()
		return
	if number_colliding_bodies == 0 || !damage_interval_timer.is_stopped(): return
	
	health_component.damage(1)
	damage_interval_timer.start()

func update_health_display():
	health_bar.value = health_component.get_health_percent()
	
func on_body_entered(body: Node2D) -> void:
	if combat_handler != null:
		combat_handler._on_body_entered(body)
		return
	if dash_component.dashing:
		return

	number_colliding_bodies += 1
	check_deal_damage()

func on_body_exited(body: Node2D) -> void:
	if combat_handler != null:
		combat_handler._on_body_exited(body)
		return
	if number_colliding_bodies == 0: return
	number_colliding_bodies -= 1

func on_damage_interval_timer_timeout() -> void:
	check_deal_damage()

func on_health_decreased() -> void:
	GameEvents.emit_player_damaged()
	update_health_display()
	_play_hurt()
	$HitRandomStreamPlayer.play_random()

func on_health_changed() -> void:
	update_health_display()

func on_ability_upgrade_added(ability_upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if ability_upgrade is Ability:
		var ability = ability_upgrade as Ability
		abilities.add_child(ability.ability_controller_scene.instantiate())
	elif ability_upgrade.id == 'player_speed':
		velocity_component.max_speed = base_speed + (base_speed * current_upgrades["player_speed"]["quantity"] * .1)

func on_arena_difficulty_increased(difficulty: int):
	var health_regeneration_quantity = MetaProgression.get_upgrade_count('health_regeneration')
	if health_regeneration_quantity > 0:
		var is_thirty_second_interval = (difficulty % 6) == 0
		if is_thirty_second_interval:
			health_component.heal(health_regeneration_quantity)



## Adds what the worn equipment gives (bag screen) to this character.
func _apply_talent_bonuses() -> void:
	var bonus := TalentTree.current_bonuses()
	if bonus.is_empty():
		return
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier *= 1.0 + float(bonus.get("damage", 0.0))
	damage_multiplier = base_damage_multiplier
	var speed := 1.0 + float(bonus.get("move_speed", 0.0))
	velocity_component.max_speed = int(round(velocity_component.max_speed * speed))
	base_movement_speed *= speed


func _apply_equipment_bonuses() -> void:
	var inventory := get_node_or_null("/root/PlayerInventory")
	if inventory == null:
		return
	var bonus: Dictionary = inventory.combat_bonuses()
	health_component.max_health += float(bonus.get("max_health", 0.0))
	var speed := float(bonus.get("speed", 0.0)) * 0.5
	velocity_component.max_speed = maxi(velocity_component.max_speed + int(round(speed)), 10)
	base_movement_speed = maxf(base_movement_speed + speed, 10.0)
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier = float(bonus.get("damage_multiplier", 1.0))
	damage_multiplier = base_damage_multiplier
