extends EntityBase
class_name EnemyBase

signal enemy_defeated(enemy: EnemyBase, experience_reward: float)

@export var enemy_data: EnemyData
## What a common monster is made of (EnemyNature); a boss has none.
@export var nature: StringName = &"":
	set(value):
		nature = value
		if value.is_empty():
			return
		var kind: Dictionary = EnemyNature.KINDS[value]
		attack_element = kind["attack"]
		resistances.assign(kind["resistances"])
@export var spell_caster: SpellCasterComponent
@export var character_sprite: AnimatedSprite2D

## The element of its touch and of its own blows; spells have theirs.
var attack_element := -1
var _generic_attack_cooldown_remaining: float = 0.0
var _target_group: StringName = Groups.PLAYER
var _forced_target: Node2D
var _forced_target_generation: int = 0


func _ready() -> void:
	super._ready()
	if spell_caster == null:
		spell_caster = get_node_or_null("SpellCaster") as SpellCasterComponent
	if character_sprite == null:
		character_sprite = get_node_or_null("Visuals/Texture") as AnimatedSprite2D
	add_to_group(Groups.ENEMY)
	if enemy_data != null:
		apply_enemy_data(enemy_data)


func _physics_process(delta: float) -> void:
	if enemy_data == null or _is_dead:
		return
	_generic_attack_cooldown_remaining = maxf(_generic_attack_cooldown_remaining - delta, 0.0)
	var target := _find_target()
	if target == null:
		velocity = Vector2.ZERO
		set_state(StateMachine.State.IDLE)
		move_and_slide()
		_play_animation(false)
		return
	var offset := target.global_position - global_position
	var distance := offset.length()
	if distance <= enemy_data.attack_range:
		velocity = Vector2.ZERO
		set_state(StateMachine.State.ATTACKING)
		if _generic_attack_cooldown_remaining <= 0.0 and spell_caster != null:
			if spell_caster.cast_next_available(target):
				_generic_attack_cooldown_remaining = enemy_data.attack_interval
		move_and_slide()
		_play_animation(false)
	elif distance <= enemy_data.aggro_range:
		velocity = offset.normalized() * base_movement_speed * movement_multiplier
		set_state(StateMachine.State.MOVING)
		move_and_slide()
		_play_animation(true)
	else:
		velocity = Vector2.ZERO
		set_state(StateMachine.State.IDLE)
		move_and_slide()
		_play_animation(false)


func apply_enemy_data(data: EnemyData) -> void:
	if data == null:
		push_error("EnemyBase cannot apply an empty EnemyData resource.")
		return
	enemy_data = data
	name = data.display_name if not data.display_name.is_empty() else data.enemy_id
	base_max_health = data.max_health
	base_max_mana = data.max_mana
	mana_regeneration = data.mana_regeneration
	base_movement_speed = data.movement_speed
	base_defense = data.defense
	resistances = data.resistances.duplicate()
	current_health = base_max_health
	current_mana = base_max_mana
	_target_group = data.target_group
	if character_sprite != null and data.sprite_frames != null:
		character_sprite.sprite_frames = data.sprite_frames
		if data.sprite_frames.has_animation("idle"):
			character_sprite.play("idle")
		elif data.sprite_frames.has_animation("walk"):
			character_sprite.play("walk")
	if spell_caster != null:
		spell_caster.configure(data.spells, self, Groups.PLAYER, data.aggro_range)
	_update_health_bar()


## Os dados do monstro (o chefão devolve o BossData), para o aviso de morte.
func get_game_data() -> GameData:
	return enemy_data


func _die() -> void:
	if _is_dead:
		return
	_on_defeated()
	super._die()


func _on_health_node_died() -> void:
	if _is_dead:
		return
	_on_defeated()
	super._on_health_node_died()


## Runs once, just before this enemy leaves the scene.
func _on_defeated() -> void:
	if enemy_data != null:
		enemy_defeated.emit(self, enemy_data.experience_reward)
		_spawn_data_loot(enemy_data.loot_scene)


func set_forced_target(target: Node2D, duration: float) -> void:
	if not is_instance_valid(target) or duration <= 0.0:
		return
	_forced_target = target
	_forced_target_generation += 1
	get_tree().create_timer(duration, false).timeout.connect(
		_clear_forced_target.bind(_forced_target_generation)
	)


func _find_target() -> Node2D:
	if is_instance_valid(_forced_target):
		return _forced_target
	var nearest: Node2D
	var nearest_distance := enemy_data.aggro_range if enemy_data != null else 400.0
	for candidate in get_tree().get_nodes_in_group(_target_group):
		if not candidate is Node2D or candidate == self:
			continue
		var target := candidate as Node2D
		var distance := global_position.distance_to(target.global_position)
		if distance <= nearest_distance:
			nearest = target
			nearest_distance = distance
	return nearest


func _clear_forced_target(generation: int) -> void:
	if generation == _forced_target_generation:
		_forced_target = null


func _spawn_data_loot(loot_scene: PackedScene) -> void:
	if loot_scene == null:
		return
	var loot := loot_scene.instantiate() as Node2D
	if loot == null:
		push_error("Enemy loot scene must have a Node2D root.")
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		push_error("Cannot spawn enemy loot without an active scene.")
		return
	scene_root.add_child(loot)
	loot.global_position = global_position


func _play_animation(moving: bool) -> void:
	if character_sprite == null or character_sprite.sprite_frames == null:
		return
	var animation_name := "walk" if moving else "idle"
	if character_sprite.sprite_frames.has_animation(animation_name) \
	and character_sprite.animation != animation_name:
		character_sprite.play(animation_name)
