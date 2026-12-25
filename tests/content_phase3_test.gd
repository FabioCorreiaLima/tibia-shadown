extends SceneTree
## Phase 3, part 2: the vocations, spells and talents that the database sends
## (tests/fixtures/phase3_content.json, made by
## tools/content/build_vocations_spells_migration.py) must be the same as the
## game's own files: entities/player/vocations/*.tres, the spells they list and
## data/talents/talent_tree.json. Also checks that ContentService keeps them.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/content_phase3_test.gd

## The spells every vocation has.
const SHARED := "res://abilities/spells/shared/"
const FIXTURE := "res://tests/fixtures/phase3_content.json"
const SPELL_FIELDS: Array[String] = [
	"display_name", "mana_cost", "cooldown", "damage", "heal_amount", "level_required",
	"duration", "area_radius", "projectile_speed", "damage_buff_multiplier", "defense_buff",
	"speed_buff_multiplier", "taunt_targets", "unlocked_by_default",
]
const VOCATION_FIELDS: Array[String] = [
	"max_health", "max_mana", "mana_regeneration", "movement_speed", "defense",
]

var _problems := 0


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_problems += 1
		print("FAIL: ", what)


func _run() -> void:
	await process_frame
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	_check(parsed is Dictionary, "the fixture is a JSON object")
	if not parsed is Dictionary:
		_finish()
		return
	var content: Dictionary = parsed
	var vocations: Dictionary = content.get("vocations", {})
	var spells: Dictionary = content.get("spells", {})
	_check(vocations.size() == 4, "4 vocations in the content")
	_check(spells.size() == 66, "66 spells in the content")
	_vocations_match(vocations, spells)
	_spells_match(spells)
	_talents_match(content.get("talents", {}))
	_service_keeps_content(content)
	_finish()


func _vocations_match(vocations: Dictionary, spells: Dictionary) -> void:
	for key: String in vocations:
		var wanted: Dictionary = vocations[key]
		var data := load("res://entities/player/vocations/%s.tres" % key) as VocationData
		_check(data != null, "%s: the vocation file loads" % key)
		if data == null:
			continue
		_check(data.vocation_id == key, "%s: vocation_id" % key)
		_check(data.display_name == str(wanted["name"]), "%s: name" % key)
		for field in VOCATION_FIELDS:
			_check(is_equal_approx(float(data.get(field)), float(wanted[field])), "%s: %s" % [key, field])
		var listed: Array = wanted["spells"]
		_check(listed.size() == data.spells.size(), "%s: same number of spells" % key)
		for index in mini(listed.size(), data.spells.size()):
			var path := data.spells[index].resource_path
			var shared := path.begins_with(SHARED)
			var stem := ("shared_" if shared else "") + path.get_file().get_basename()
			_check(stem == str(listed[index]), "%s: spell %d is %s" % [key, index, stem])
			_check(spells.has(str(listed[index])) and str(spells[str(listed[index])]["vocation"]) == ("all" if shared else key), "%s: %s belongs to it" % [key, listed[index]])


func _spells_match(spells: Dictionary) -> void:
	for key: String in spells:
		var wanted: Dictionary = spells[key]
		var path := SHARED + key.trim_prefix("shared_") + ".tres"
		if wanted["vocation"] != "all":
			path = "res://abilities/spells/%s/%s.tres" % [wanted["vocation"], key]
		var data := load(path) as SpellData
		_check(data != null, "%s: the spell file loads" % key)
		if data == null:
			continue
		_check(data.spell_name == str(wanted["spell_name"]), "%s: spell_name" % key)
		for field in SPELL_FIELDS:
			var actual: Variant = data.get(field)
			if actual is float:
				_check(is_equal_approx(actual, float(wanted[field])), "%s: %s" % [key, field])
			else:
				_check(actual == wanted[field], "%s: %s" % [key, field])
		_check(SpellData.CastType.keys()[data.cast_type].to_lower() == str(wanted["cast_type"]), "%s: cast_type" % key)
		_check(SpellData.Element.keys()[data.element].to_lower() == str(wanted["element"]), "%s: element" % key)
		_check(str(data.support_target_group) == str(wanted["support_target_group"]), "%s: support_target_group" % key)
		_check(data.icon != null and data.icon.resource_path.get_file().get_basename() == str(wanted["icon"]), "%s: icon" % key)


func _talents_match(talents: Dictionary) -> void:
	var nodes: Array = talents.get("nodes", [])
	# Loaded at run time: TalentTree uses the ClassManager autoload, which a
	# --script test cannot see while it is being compiled.
	var talent_tree: GDScript = load("res://abilities/talents/talent_tree.gd")
	var own: Array = talent_tree.nodes()
	var tree: Dictionary = talent_tree.data()
	for field in ["points_per_levels", "columns", "rows"]:
		_check(int(talents.get(field, 0)) == int(tree.get(field, -1)), "talents: %s" % field)
	# The two talents that replaced the old upgrades after a hunt.
	var from_upgrades: Dictionary = talent_tree.bonuses(["hunter_instinct", "regeneration"])
	_check(is_equal_approx(float(from_upgrades.get("vial_drop", 0.0)), 0.2), "talent hunter_instinct: vial_drop 0.2")
	_check(is_equal_approx(float(from_upgrades.get("health_regen", 0.0)), 0.5), "talent regeneration: health_regen 0.5")
	_check(nodes.size() == own.size() and nodes.size() == 17, "talents: 17 nodes")
	for index in mini(nodes.size(), own.size()):
		var wanted: Dictionary = nodes[index]
		var node: Dictionary = own[index]
		for field in ["id", "title", "desc", "parent", "branch"]:
			_check(str(wanted[field]) == str(node[field]), "talent %s: %s" % [wanted["id"], field])
		for field in ["col", "row", "level", "cost"]:
			_check(int(wanted[field]) == int(node[field]), "talent %s: %s" % [wanted["id"], field])
		var bonus: Dictionary = node["bonus"]
		var wanted_bonus: Dictionary = wanted["bonus"]
		_check(bonus.size() == wanted_bonus.size(), "talent %s: bonus size" % wanted["id"])
		for bonus_name: String in bonus:
			_check(wanted_bonus.has(bonus_name) and is_equal_approx(float(bonus[bonus_name]), float(wanted_bonus[bonus_name])), "talent %s: bonus %s" % [wanted["id"], bonus_name])


func _service_keeps_content(content: Dictionary) -> void:
	var service: Node = root.get_node("ContentService")
	ItemDatabase.use_bundled_file()
	var applied: Dictionary = {
		"version": 11,
		"items": {"blade": {"name": "Lâmina", "type": "sword", "slot": "weapon", "rarity": "rare", "level": 3, "vocations": [], "price": 10, "sell": 2, "desc": ""}},
		"merchants": {},
		"vocations": content["vocations"],
		"spells": content["spells"],
		"talents": content["talents"],
	}
	_check(service.apply(applied), "content with the new sections is applied")
	_check(service.vocations.size() == 4 and service.spells.size() == 66, "the service keeps vocations and spells")
	_check(service.talents.get("nodes", []).size() == 17, "the service keeps the talents")
	_check(service.apply({"version": 12, "items": applied["items"], "merchants": {}}), "older content without the new sections still applies")
	_check(service.vocations.is_empty() and service.spells.is_empty() and service.talents.is_empty(), "missing sections leave the service empty")
	ItemDatabase.use_bundled_file()


func _finish() -> void:
	if _problems == 0:
		print("CONTENT_PHASE3_TEST_PASSED")
		quit(0)
	else:
		print("CONTENT_PHASE3_TEST_FAILED (%d)" % _problems)
		quit(1)
