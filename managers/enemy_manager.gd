extends Node

## Just past the sides of an upright phone screen (half of 432 px at zoom 1.3 = 166).
const SPAWN_RADIUS: int = 200
const ROSTER_ENEMY_SCENE: PackedScene = preload("res://entities/enemies/scenes/animated_enemy.tscn")
## How many monsters come each time: about 800 in a whole hunt. Their strength
## (StageBalance) and what each pays (the server's EXPERIENCE_RULES, GOLD_RULES
## and LOOT_RULES) go together with it: twice the monsters, about half of each.
const GROUP := 2
## Above this many monsters alive the timer skips its turn, so a player who only
## runs away doesn't bring the frame rate down.
const MAX_ALIVE := 80
## In a stage where the classics live too, how many of the newcomers are of the roster.
const ROSTER_SHARE := 0.5
## How often a monster of the roster comes, unless its entry says another "weight".
const USUAL_WEIGHT := 10
## The roster's bosses only join the hunt from here on.
const ROSTER_BOSS_DIFFICULTY := 24
## Seconds taken off the wait between groups at each step of difficulty, and at most.
const SPAWN_TIME_STEP := 0.1 / 12
const MAX_SPAWN_TIME_OFF := 0.7
## The classics (StageCreatures.CLASSIC) that join a hunt as it gets harder, and
## how often each one comes: difficulty -> [id, weight].
const CLASSIC_WAVES := {
	0: ["mummy", 10], 6: ["wizard", 15], 12: ["orc", 12], 18: ["bat", 10], 24: ["demon", 8], 36: ["bloodmonster", 6],
}
const BOSS_SCENE: PackedScene = preload("res://entities/bosses/base/boss_base.tscn")

@export var arena_time_manager: ArenaTimeManager
@export var stage_profile: EnemyStageProfile
@export var data_boss: BossData

@onready var timer := $Timer

var base_spawn_time := 0.0
var _classic_table := WeightedTable.new()
var _roster_table := WeightedTable.new()
var _roster_bosses: Array[Dictionary] = []
var _balance: StageBalance

func _ready() -> void:
	_load_roster()
	_add_newcomers(0)
	base_spawn_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)
	if data_boss != null:
		arena_time_manager.boss_time_started.connect(_on_boss_time_started)

func get_spawn_position() -> Vector2:
	var player := Groups.first_player(self)
	if player == null:
		return Vector2.ZERO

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
	for i in GROUP:
		var enemy := _new_monster()
		if enemy != null:
			enemy.rage.wait_time = EnemyRage.step_seconds(arena_time_manager.arena_difficulty)
			_add_to_stage(enemy)


## A monster of the stage's own list or, where they live too, a classic.
func _new_monster() -> StageEnemy:
	if stage_profile == null or (stage_profile.with_classics and randf() >= ROSTER_SHARE):
		return (_classic_table.pick_item() as PackedScene).instantiate() as StageEnemy
	var entry: Variant = _roster_table.pick_item()
	if entry == null:
		return null
	var enemy := ROSTER_ENEMY_SCENE.instantiate() as AnimatedEnemy
	enemy.configure(entry, StageCreatures.frames_for(str(entry["family"])), _balance)
	return enemy


func _add_to_stage(enemy: Node2D) -> void:
	Groups.entities_layer(self).add_child(enemy)
	enemy.global_position = get_spawn_position()


## The clock ran out: no more monsters, only the boss and those already here.
func _on_boss_time_started() -> void:
	timer.stop()
	var boss := BOSS_SCENE.instantiate() as BossBase
	boss.boss_data = data_boss
	boss.danger_damage = ApiClient.danger.damage_multiplier()
	_add_to_stage(boss)
	# Danger levels make the boss tougher too, and it hits harder.
	var danger_health: float = ApiClient.danger.health_multiplier()
	if danger_health > 1.0:
		boss.base_max_health *= danger_health
		boss.current_health = boss.base_max_health
	boss.arrive()
	boss.boss_defeated.connect(arena_time_manager.on_boss_defeated)


func _load_roster() -> void:
	if stage_profile == null:
		return
	var residents := StageCreatures.roster_of(stage_profile)
	if residents.is_empty():
		push_error("The monster roster is missing or empty: %s" % StageCreatures.ROSTER_PATH)
	_balance = StageBalance.new(StageRegistry.level_of(stage_profile.id), residents)
	for monster in residents:
		if bool(monster.get("boss", false)):
			_roster_bosses.append(monster)
		else:
			_roster_table.add_item(monster, int(monster.get("weight", USUAL_WEIGHT)))


func on_arena_difficulty_increased(arena_difficulty: int) -> void:
	timer.wait_time = base_spawn_time - minf(SPAWN_TIME_STEP * arena_difficulty, MAX_SPAWN_TIME_OFF)
	_add_newcomers(arena_difficulty)


## The monsters that start to come at this difficulty.
func _add_newcomers(arena_difficulty: int) -> void:
	if arena_difficulty == ROSTER_BOSS_DIFFICULTY:
		for boss in _roster_bosses:
			_roster_table.add_item(boss, USUAL_WEIGHT)
	if CLASSIC_WAVES.has(arena_difficulty) and (stage_profile == null or stage_profile.with_classics):
		var wave: Array = CLASSIC_WAVES[arena_difficulty]
		_classic_table.add_item(load(StageCreatures.classic(wave[0])["scene"]), wave[1])
