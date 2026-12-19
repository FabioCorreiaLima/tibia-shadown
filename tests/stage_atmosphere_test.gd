extends SceneTree
## Every stage has its own ground (no stage keeps the old sand arena), and the
## rainy stages bring rain, its sound on the AMBIENT bus and lightning.

const RAINY := ["dark_forest", "poison_swamp", "porto_naufragado", "claustro_dos_monges"]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fails := 0
	if AudioServer.get_bus_index("AMBIENT") < 0:
		push_error("no AMBIENT bus"); fails += 1
	var reg = load("res://world/stages/stage_registry.gd")
	var seen := {}
	for st in reg.STAGES:
		var sid := str(st["id"])
		var scene := load(str(st["scene"])) as PackedScene
		var stage := scene.instantiate()
		var map := stage.get_node_or_null("ChurchStage")
		if map == null:
			push_error("%s: still the plain arena" % sid); fails += 1
		else:
			var path := str(map.get("layout_path"))
			if seen.has(path):
				push_error("%s shares its map with %s" % [sid, seen[path]]); fails += 1
			seen[path] = sid
		stage.free()
	for sid in RAINY + ["ice_caverns"]:
		change_scene_to_file(_scene_of(reg, sid))
		await create_timer(0.6).timeout
		var atm = current_scene.get_node_or_null("StageAtmosphere")
		if atm == null:
			push_error("%s: no atmosphere" % sid); fails += 1
			continue
		if sid in RAINY:
			var sound := atm.get_node_or_null("RainSound") as AudioStreamPlayer
			if atm.get_node_or_null("Rain") == null or sound == null:
				push_error("%s: no rain" % sid); fails += 1
			elif sound.bus != &"AMBIENT" or not (sound.stream as AudioStreamOggVorbis).loop:
				push_error("%s: rain sound not looping on AMBIENT" % sid); fails += 1
			atm._flash()
			if atm.flashes != 1:
				push_error("%s: no lightning" % sid); fails += 1
		elif atm.get_node_or_null("Specks") == null or atm.get_node_or_null("Rain") != null:
			push_error("%s: should have snow and no rain" % sid); fails += 1
	print("FAILED %d" % fails if fails > 0 else "STAGE_ATMOSPHERE_TEST_PASSED")
	quit(1 if fails > 0 else 0)


func _scene_of(reg, sid: String) -> String:
	for st in reg.STAGES:
		if str(st["id"]) == sid:
			return str(st["scene"])
	return ""
