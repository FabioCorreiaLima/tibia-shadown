extends SceneTree
## Checks the built stages (five church ones with a painted floor, five wild
## ones made of shared tiles): each builds its floor, prefab props and walls,
## drops the old tile map, keeps the player's start free and spawns
## its own boss.  Run:
## godot --headless --path . --audio-driver Dummy --script res://tests/church_stage_test.gd

const CHURCH_STAGES := {
	"praca_da_capela": "bell_gargoyle",
	"nave_da_catedral": "stained_glass_knight",
	"claustro_dos_monges": "spectral_abbess",
	"salao_das_estatuas": "awakened_statue",
	"catedral_profanada": "profane_archbishop",
	"oasis_das_dunas": "dune_scarab",
	"porto_naufragado": "armored_crab",
	"forja_vulcanica": "magma_smith",
	"bosque_dos_cogumelos": "spore_queen",
	"cidadela_celeste": "storm_griffin",
	"mina_abandonada": "ore_golem",
	"caverna_de_cristal": "crystal_spider",
	"campo_de_cinzas": "ash_phoenix",
	"bosque_das_ruinas": "crimson_archmage",
	"templo_em_ruinas": "temple_prophet",
	"terra_dos_mortos": "vampire_lord",
	"fortaleza_dos_anoes": "dwarf_king",
	"acampamento_orc": "orc_chief",
	"terra_amaldicoada": "flesh_warlock",
	"templo_submerso": "drowned_king",
}

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition and not _failed:
		_failed = true
		push_error("CHURCH_STAGE_TEST_FAILED: " + message)
		quit(1)


func _run() -> void:
	await process_frame
	for stage_id in CHURCH_STAGES:
		var stage := _stage(stage_id)
		_check(not stage.is_empty(), "%s is in the stage list" % stage_id)
		_check(StageRegistry.is_available(stage), "%s can be opened" % stage_id)
		var scene := load(str(stage["scene"])) as PackedScene
		_check(scene != null, "%s scene loads" % stage_id)
		var arena := scene.instantiate()
		root.add_child(arena)
		await process_frame
		await process_frame
		await physics_frame
		await physics_frame
		var church := arena.get_node_or_null("ChurchStage") as ChurchStage
		_check(church != null, "%s has its church map" % stage_id)
		_check(arena.get_node_or_null("TileMap") == null, "%s dropped the old tile map" % stage_id)
		var terrain := church.get_node_or_null("Terrain") as TileMapLayer
		_check(church.get_node_or_null("Ground") is Sprite2D or terrain != null, "%s has a floor" % stage_id)
		if terrain != null:
			_check(church.tiles_built == 96 * 48, "%s fills its tile grid, got %d" % [stage_id, church.tiles_built])
			_check(terrain.tile_set != null and terrain.tile_set.get_physics_layers_count() == 1, "%s tiles can block" % stage_id)
		_check(church.props_built >= 20, "%s has props, got %d" % [stage_id, church.props_built])
		_check(church.solids_built >= 10, "%s has walls, got %d" % [stage_id, church.solids_built])
		_check(church.props_animated >= 4, "%s has moving props, got %d" % [stage_id, church.props_animated])
		var entities := arena.get_node("Entities")
		var props_in_entities := 0
		for child in entities.get_children():
			if str(child.name).begins_with("Prop_"):
				props_in_entities += 1
				_check(child is PrefabProp, "%s prop %s is a prefab" % [stage_id, child.name])
		_check(props_in_entities == church.props_built, "%s props stand among the creatures" % stage_id)

		# The player starts on open floor.
		var player := arena.get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
		_check(player != null, "%s has a player" % stage_id)
		var query := PhysicsPointQueryParameters2D.new()
		query.position = player.global_position
		query.collision_mask = 1
		var hits := root.world_2d.direct_space_state.intersect_point(query)
		_check(hits.is_empty(), "%s start is free, hit %d solids" % [stage_id, hits.size()])

		# Walls close the map: a ray from the start to far away hits something.
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var ray := PhysicsRayQueryParameters2D.create(player.global_position, player.global_position + dir * 4000.0, 1)
			_check(not root.world_2d.direct_space_state.intersect_ray(ray).is_empty(), "%s is closed to the %s" % [stage_id, dir])

		# The camera stops at the map's sides and bottom.
		var camera := arena.get_node("GameCamera") as Camera2D
		_check(camera.limit_left == -320 and camera.limit_right == 1216 and camera.limit_bottom == 592,
			"%s camera stays on the map" % stage_id)
		_check(camera.limit_top < -176, "%s leaves room above the map for the panels" % stage_id)

		var manager := arena.get_node("EnemyManager")
		# Monsters appear on open ground, not in water, lava or sky.
		var stuck := 0
		for i in 40:
			var spot: Vector2 = manager.call("get_spawn_position")
			var spot_query := PhysicsPointQueryParameters2D.new()
			spot_query.position = spot
			spot_query.collision_mask = 1
			if not root.world_2d.direct_space_state.intersect_point(spot_query).is_empty():
				stuck += 1
		_check(stuck <= 2, "%s spawns monsters inside walls %d of 40 times" % [stage_id, stuck])
		var boss_data := manager.get("data_boss") as BossData
		_check(boss_data != null and boss_data.enemy_id == CHURCH_STAGES[stage_id], "%s spawns %s" % [stage_id, CHURCH_STAGES[stage_id]])
		_check(boss_data.stage_id == stage_id, "%s boss belongs to the stage" % stage_id)
		arena.queue_free()
		await process_frame

	if not _failed:
		print("CHURCH_STAGE_TEST_PASSED")
		quit(0)


func _stage(stage_id: String) -> Dictionary:
	for stage in StageRegistry.all():
		if str(stage["id"]) == stage_id:
			return stage
	return {}
