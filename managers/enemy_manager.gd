extends Node

## Just past the sides of an upright phone screen (half of 432 px at zoom 1.3 = 166).
const SPAWN_RADIUS: int = 200
const ELUSION_ENEMY_SCENE: PackedScene = preload("res://entities/enemies/scenes/animated_enemy.tscn")
## Above this many monsters alive the timer skips its turn, so a player who only
## runs away doesn't bring the frame rate down.
const MAX_ALIVE := 80

@export var basic_enemy_scene: PackedScene
@export var wizard_enemy_scene: PackedScene
@export var bat_enemy_scene: PackedScene
@export var orc_enemy_scene: PackedScene
@export var demon_enemy_scene: PackedScene
@export var blood_monster_enemy_scene: PackedScene
@export var arena_time_manager: ArenaTimeManager
@export var stage_profile: EnemyStageProfile
@export var data_enemy_roster: Array[EnemyData] = []
@export var data_enemy_scene: PackedScene = preload("res://entities/enemies/base/enemy_base.tscn")
@export var data_boss: BossData
@export var data_boss_scene: PackedScene = preload("res://entities/bosses/base/boss_base.tscn")

@onready var timer := $Timer

var base_spawn_time := 0.0
var enemy_table := WeightedTable.new()
var _elusion_roster: Array[Dictionary] = []
var _elusion_profiles_by_id: Dictionary = {}
var _arena_difficulty := 0

func _ready() -> void:
	enemy_table.add_item(basic_enemy_scene, 10)
	_load_elusion_roster()
	base_spawn_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)
	if data_boss != null:
		arena_time_manager.boss_time_started.connect(_on_boss_time_started)

func get_spawn_position() -> Vector2:
	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	if player == null: return Vector2.ZERO

	var origin: Vector2 = player.global_position
	var space := get_tree().root.world_2d.direct_space_state
	var start_angle := randf_range(0, TAU)
	# Stages with water, lava or open sky block many directions, so try twelve
	# directions at full distance, then closer in, and take the first spot the
	# player can see that is not inside a solid tile.
	for factor in [1.0, 0.6, 0.4, 0.25]:
		for i in 12:
			var direction := Vector2.RIGHT.rotated(start_angle + TAU * float(i) / 12.0)
			var spot: Vector2 = origin + direction * SPAWN_RADIUS * factor
			if _spawn_spot_free(space, origin, spot, direction):
				return spot
	# Boxed in on every side: spawn just next to the player rather than in a wall.
	return origin + Vector2.RIGHT.rotated(start_angle) * 24.0


func _spawn_spot_free(space: PhysicsDirectSpaceState2D, origin: Vector2, spot: Vector2, direction: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(origin, spot + direction * 20, 1)
	if not space.intersect_ray(ray).is_empty():
		return false
	var point := PhysicsPointQueryParameters2D.new()
	point.position = spot
	point.collision_mask = 1
	return space.intersect_point(point).is_empty()


func on_timer_timeout() -> void:
	timer.start()
	if get_tree().get_node_count_in_group(Groups.ENEMY) >= MAX_ALIVE:
		return
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot spawn an enemy: entities_layer group was not found.")
		return

	if not data_enemy_roster.is_empty():
		_spawn_data_enemy(entities_layer)
		return

	if stage_profile != null:
		_spawn_elusion_enemy(entities_layer)
		return

	if not _elusion_roster.is_empty() and randf() < 0.35:
		_spawn_elusion_enemy(entities_layer)
	else:
		var enemy_scene := enemy_table.pick_item() as PackedScene
		if enemy_scene == null:
			push_error("Cannot spawn an enemy: the enemy table is empty.")
			return
		var enemy := enemy_scene.instantiate() as Node2D
		entities_layer.add_child(enemy)
		enemy.global_position = get_spawn_position()


func _spawn_data_enemy(entities_layer: Node) -> void:
	var data := data_enemy_roster[randi_range(0, data_enemy_roster.size() - 1)]
	if data == null:
		push_error("Cannot spawn an enemy from an empty EnemyData entry.")
		return
	var enemy := data_enemy_scene.instantiate() as EnemyBase
	if enemy == null:
		push_error("The data-driven enemy scene must have an EnemyBase root.")
		return
	enemy.enemy_data = data
	entities_layer.add_child(enemy)
	enemy.global_position = get_spawn_position()


## The clock ran out: no more monsters, only the boss and those already here.
func _on_boss_time_started() -> void:
	timer.stop()
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot spawn the boss: entities_layer group was not found.")
		arena_time_manager.finish_stage()
		return
	_spawn_data_boss(entities_layer)


func _spawn_data_boss(entities_layer: Node) -> void:
	var boss := data_boss_scene.instantiate() as BossBase
	if boss == null:
		push_error("The data-driven boss scene must have a BossBase root.")
		arena_time_manager.finish_stage()
		return
	boss.boss_data = data_boss
	boss.danger_damage = ApiClient.danger_damage_multiplier()
	entities_layer.add_child(boss)
	# Danger levels make the boss tougher too, and it hits harder.
	var danger_health: float = ApiClient.danger_health_multiplier()
	if danger_health > 1.0:
		boss.base_max_health *= danger_health
		boss.current_health = boss.base_max_health
	boss.global_position = get_spawn_position()
	boss.arrive()
	boss.boss_defeated.connect(arena_time_manager.on_boss_defeated)


func _load_elusion_roster() -> void:
	_elusion_profiles_by_id = StageCreatures.roster_by_id()
	_elusion_roster.assign(_elusion_profiles_by_id.values())
	if _elusion_roster.is_empty():
		push_error("The monster roster is missing or empty: %s" % StageCreatures.ROSTER_PATH)


func _spawn_elusion_enemy(entities_layer: Node) -> void:
	var eligible_profiles := _get_eligible_elusion_profiles()
	if eligible_profiles.is_empty():
		return

	var profile: Dictionary = eligible_profiles[randi_range(0, eligible_profiles.size() - 1)]
	var enemy := ELUSION_ENEMY_SCENE.instantiate() as AnimatedEnemy
	if enemy == null:
		push_error("Could not instantiate the imported Elusion enemy scene.")
		return
	var sprite_frames := StageCreatures.frames_for(str(profile["family"]))
	enemy.configure_imported_profile(profile, sprite_frames)
	entities_layer.add_child(enemy)
	enemy.global_position = get_spawn_position()

func _get_eligible_elusion_profiles() -> Array[Dictionary]:
	var eligible_profiles: Array[Dictionary] = []
	var hp_limit := 150.0 * pow(1.22, _arena_difficulty)
	var profiles_to_consider := _elusion_roster
	if stage_profile != null:
		profiles_to_consider = []
		for profile_id in stage_profile.enemy_profile_ids:
			if not _elusion_profiles_by_id.has(profile_id):
				push_error("Unknown enemy profile '%s' in stage '%s'." % [profile_id, stage_profile.id])
				continue
			profiles_to_consider.append(_elusion_profiles_by_id[profile_id])

	for profile in profiles_to_consider:
		var is_boss := bool(profile.get("boss", false))
		if is_boss and _arena_difficulty < 24:
			continue
		if stage_profile == null and float(profile.get("max_hp", 0.0)) > hp_limit:
			continue
		eligible_profiles.append(profile)
	return eligible_profiles

func on_arena_difficulty_increased(arena_difficulty: int) -> void:
	_arena_difficulty = arena_difficulty
	var time_off := (.1 / 12) * arena_difficulty
	time_off = minf(time_off, .7)
	timer.wait_time = base_spawn_time - time_off
	if arena_difficulty == 6:
		enemy_table.add_item(wizard_enemy_scene, 15)
	if arena_difficulty == 12:
		enemy_table.add_item(orc_enemy_scene, 12)
	if arena_difficulty == 18:
		enemy_table.add_item(bat_enemy_scene, 10)
	if arena_difficulty == 24:
		enemy_table.add_item(demon_enemy_scene, 8)
	if arena_difficulty == 36:
		enemy_table.add_item(blood_monster_enemy_scene, 6)
