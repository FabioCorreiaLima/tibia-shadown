extends SceneTree
## Every spell has a cast sound and a hit sound that exist, the basic attacks
## have theirs, and the same sound can't pile up on itself.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fails := 0
	var spells := 0
	for path in _spell_files("res://abilities/spells"):
		var spell := load(path) as SpellData
		if spell == null:
			continue
		spells += 1
		for sound in [CombatSfx.cast_sound(spell), CombatSfx.impact_sound(spell)]:
			if not ResourceLoader.exists(CombatSfx.DIR + sound + ".ogg"):
				push_error("%s: no sound %s" % [path, sound]); fails += 1
	if spells < 20:
		push_error("only %d spells found" % spells); fails += 1
	for sound in ["sword_swing", "sword_hit", "bow_release", "arrow_hit", "cast_fire", "impact_fire",
			"cast_ice", "impact_ice", "chain_zap", "explosion"]:
		if not ResourceLoader.exists(CombatSfx.DIR + sound + ".ogg"):
			push_error("no sound %s" % sound); fails += 1
	var heal := SpellData.new()
	heal.heal_amount = 20.0
	heal.cast_type = SpellData.CastType.TARGET
	if CombatSfx.cast_sound(heal) != "heal_chime":
		push_error("heal: %s" % CombatSfx.cast_sound(heal)); fails += 1
	var wave := SpellData.new()
	wave.cast_type = SpellData.CastType.WAVE
	wave.element = SpellData.Element.ICE
	if CombatSfx.cast_sound(wave) != "wave_sweep" or CombatSfx.impact_sound(wave) != "impact_ice":
		push_error("wave: %s %s" % [CombatSfx.cast_sound(wave), CombatSfx.impact_sound(wave)]); fails += 1
	# the same sound twice in a row: the second is skipped
	var holder := Node2D.new()
	root.add_child(holder)
	var first := CombatSfx.play(holder, "impact_fire", Vector2.ZERO)
	var second := CombatSfx.play(holder, "impact_fire", Vector2.ZERO)
	if not first or second:
		push_error("throttle: %s %s" % [first, second]); fails += 1
	if CombatSfx.played.back() != "impact_fire":
		push_error("played: %s" % str(CombatSfx.played)); fails += 1
	print("FAILED %d" % fails if fails > 0 else "COMBAT_SFX_TEST_PASSED")
	quit(1 if fails > 0 else 0)


func _spell_files(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for name in dir.get_files():
		if name.ends_with(".tres"):
			found.append(dir_path + "/" + name)
	for sub in dir.get_directories():
		found.append_array(_spell_files(dir_path + "/" + sub))
	return found
