extends SceneTree
## Checks the bosses, the stages that hold them and the townspeople.  Run:
## godot --headless --path . --audio-driver Dummy --script res://tests/boss_npc_test.gd

const STAGE_BOSSES := {
	"dark_forest": "thorn_matriarch",
	"lich_inferno": "abyssal_behemoth",
	"ancient_ruins": "crowned_beholder",
	"ice_caverns": "glacial_colossus",
	"forgotten_crypt": "ossuary_king",
	"poison_swamp": "mire_hydra",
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
## The common monsters are up to 60 pixels tall on the screen.
const BOSS_HEIGHT := 60.0
const NEW_NPCS := ["hunter", "alchemist", "traveler", "priest", "adventurer"]

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


## Kills the boss and looks at the animation of the body it leaves.
func _check_body(boss: BossBase, pose: String, message: String) -> void:
	var holder := boss.get_parent()
	boss.take_damage(boss.base_max_health * 2.0)
	await process_frame
	await process_frame
	var bodies := holder.get_children().filter(func(child: Node) -> bool: return child is Corpse)
	_check(not bodies.is_empty() and str((bodies.back().get_child(0) as AnimatedSprite2D).animation).begins_with(pose), message)


func _check(condition: bool, message: String) -> void:
	if not condition and not _failed:
		_failed = true
		push_error("BOSS_NPC_TEST_FAILED: " + message)
		quit(1)


func _run() -> void:
	await process_frame
	var bosses := BossRegistry.all()
	_check(bosses.size() == 26, "twenty-six bosses in the registry, got %d" % bosses.size())
	for boss in bosses:
		_check(not boss.display_name.is_empty() and not boss.title.is_empty(), "%s has a name and title" % boss.enemy_id)
		_check(boss.phases.size() >= 3, "%s has three phases" % boss.enemy_id)
		_check(boss.sprite_frames != null and (boss.sprite_frames.has_animation("idle") or boss.sprite_frames.has_animation("idledown")), "%s has an idle animation" % boss.enemy_id)
		for phase in boss.phases:
			_check(phase != null and not phase.spells.is_empty(), "%s phase has spells" % boss.enemy_id)
			for spell in phase.spells:
				_check(spell != null and spell.effect_scene != null, "%s spell has an effect" % boss.enemy_id)
		_check(StageRegistry.is_available(_stage(boss.stage_id)), "%s stage %s is open" % [boss.enemy_id, boss.stage_id])
	for boss_id in ["thorn_matriarch", "glacial_colossus", "ossuary_king", "mire_hydra", "bell_gargoyle", "stained_glass_knight", "spectral_abbess", "awakened_statue", "profane_archbishop", "dune_scarab", "armored_crab", "magma_smith", "spore_queen", "storm_griffin", "ore_golem", "crystal_spider", "ash_phoenix", "crimson_archmage", "temple_prophet", "vampire_lord", "dwarf_king", "orc_chief", "flesh_warlock", "drowned_king"]:
		var data := load("res://entities/bosses/data/%s.tres" % boss_id) as BossData
		# Bosses reuse monster sheets from the project: plain or one per
		# direction, and not every sheet has attack or death rows.
		for anim in ["idle", "walk"]:
			_check(data.sprite_frames.has_animation(anim) or data.sprite_frames.has_animation(anim + "down"), "%s has %s" % [boss_id, anim])
		_check(_height_on_screen(data) >= BOSS_HEIGHT, "%s is drawn bigger than a monster" % boss_id)
		_check(data.portrait != null, "%s has a portrait" % boss_id)

	# Every stage scene spawns its own boss.
	for stage_id in STAGE_BOSSES:
		var stage := _stage(stage_id)
		var scene := load(str(stage["scene"])) as PackedScene
		_check(scene != null, "stage scene %s loads" % stage_id)
		var state := scene.get_state()
		var found := ""
		for i in state.get_node_count():
			if str(state.get_node_name(i)) != "EnemyManager":
				continue
			for p in state.get_node_property_count(i):
				if str(state.get_node_property_name(i, p)) == "data_boss":
					found = (state.get_node_property_value(i, p) as BossData).enemy_id
		_check(found == STAGE_BOSSES[stage_id], "%s spawns %s, got '%s'" % [stage_id, STAGE_BOSSES[stage_id], found])

	# A boss in play: bigger sprite, top bar, phases change as it loses health.
	var holder := Node2D.new()
	root.add_child(holder)
	var boss := load("res://entities/bosses/base/boss_base.tscn").instantiate() as BossBase
	boss.boss_data = load("res://entities/bosses/data/glacial_colossus.tres") as BossData
	holder.add_child(boss)
	await process_frame
	_check(boss.figure_size.y >= BOSS_HEIGHT and is_equal_approx((boss.get_node("Visuals") as Node2D).scale.x, boss.boss_data.sprite_scale), "boss drawn bigger")
	_check(boss.get_node_or_null("BossBar") != null, "boss bar shown")
	_check(boss.current_phase_index == 0, "starts in first phase")
	boss.take_damage(boss.base_max_health * 0.5)
	_check(boss.current_phase_index == 1, "second phase at half health, got %d" % boss.current_phase_index)
	boss.take_damage(boss.base_max_health * 0.3)
	_check(boss.current_phase_index == 2, "last phase near the end")
	await _check_body(boss, "idle", "a boss with no death drawn falls as it stood")
	var vampire := load("res://entities/bosses/base/boss_base.tscn").instantiate() as BossBase
	vampire.boss_data = load("res://entities/bosses/data/vampire_lord.tres") as BossData
	holder.add_child(vampire)
	await process_frame
	await _check_body(vampire, "death", "a boss with its death drawn plays it")

	# Townspeople.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/town/data/hub_layout.json"))
	var ids := []
	for npc in layout["npcs"]:
		ids.append(str(npc["id"]))
	for npc_id in NEW_NPCS:
		_check(ids.has(npc_id), "town has %s" % npc_id)
		_check(ResourceLoader.exists("res://entities/npcs/animations/%s.tres" % npc_id), "%s has animations" % npc_id)
		_check(ResourceLoader.exists("res://entities/npcs/portraits/npc_%s.png" % npc_id), "%s has a portrait" % npc_id)
	_check(ItemDatabase.merchant_stock("alchemy").size() > 0, "alchemist sells something")

	if not _failed:
		print("BOSS_NPC_TEST_PASSED")
		quit(0)


func _height_on_screen(data: BossData) -> float:
	var idle := "idle" if data.sprite_frames.has_animation("idle") else "idledown"
	return data.sprite_frames.get_frame_texture(idle, 0).get_image().get_used_rect().size.y * data.sprite_scale


func _stage(stage_id: String) -> Dictionary:
	for stage in StageRegistry.all():
		if str(stage["id"]) == stage_id:
			return stage
	return {}
