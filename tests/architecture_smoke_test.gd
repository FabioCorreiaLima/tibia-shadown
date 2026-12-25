extends Node

const VOCATION_PATHS: Dictionary = {
	"knight": "res://entities/player/vocations/knight.tres",
	"paladin": "res://entities/player/vocations/paladin.tres",
	"sorcerer": "res://entities/player/vocations/sorcerer.tres",
	"druid": "res://entities/player/vocations/druid.tres"
}

const PLAYER_CLASS_PATHS: Dictionary = {
	"knight": "res://entities/player/classes/knight.tres",
	"paladin": "res://entities/player/classes/paladin.tres",
	"sorcerer": "res://entities/player/classes/sorcerer.tres",
	"druid": "res://entities/player/classes/druid.tres"
}

const EXPECTED_SPELLS: Dictionary = {
	"knight": [
		"exori hur", "exori", "exori amp kor", "exori ico",
		"exori mas", "exori min", "utori kor",
		"exori gran", "exori gran amp kor", "exori gran hur", "exori gran ico",
		"exori gran mas", "exori gran min", "utori gran kor"
	],
	"paladin": [
		"exori san", "exevo mas san", "exevo tempo mas san", "exori con",
		"exori mas san", "exori min paladin", "utori san", "exevo gran mas san",
		"exevo tempo gran mas san", "exori gran con", "exori gran mas san", "exori gran min paladin",
		"exori gran san", "utori gran san"
	],
	"sorcerer": [
		"exori vis", "exevo gran mas flam", "exevo gran mas vis", "exevo vis lux",
		"exori flam", "exori mort", "utori mort", "exevo gran vis lux",
		"exevo ultra mas flam", "exevo ultra mas vis", "exori gran flam", "exori gran mort",
		"exori gran vis", "utori gran mort"
	],
	"druid": [
		"exori frigo", "exevo frigo hur", "exevo gran mas frigo", "exevo ulus tera",
		"exori moe ico", "exori tera", "utori pox", "exevo gran frigo hur",
		"exevo gran ulus tera", "exevo ultra mas frigo", "exori gran frigo", "exori gran moe ico",
		"exori gran tera", "utori gran pox"
	]
}
## What every vocation has after its own.
const SHARED_SPELLS: Array[String] = [
	"auto loot", "exura", "utamo tempo", "utani hur", "utevo res",
	"utito tempo", "utura", "wealth duplex", "xp boost", "utevo gran res"
]

var _failed: bool = false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(ClassManager.PLAYER_CLASSES.size() == 4, "ClassManager must expose all four vocations.")
	for class_id in PLAYER_CLASS_PATHS:
		var player_class := load(PLAYER_CLASS_PATHS[class_id]) as PlayerClass
		_check(player_class != null, "Could not load player class: %s" % class_id)
		if player_class != null:
			_check(player_class.vocation_data != null, "%s has no VocationData." % class_id)
			var has_attack := false
			for animation_name in player_class.vocation_data.sprite_frames.get_animation_names():
				has_attack = has_attack or str(animation_name).begins_with("attack")
			_check(has_attack, "%s has no attack animation." % class_id)

	var loaded_vocations: Dictionary = {}
	for vocation_id in VOCATION_PATHS:
		var vocation := load(VOCATION_PATHS[vocation_id]) as VocationData
		_check(vocation != null, "Could not load vocation resource: %s" % vocation_id)
		if vocation == null:
			continue
		loaded_vocations[vocation_id] = vocation
		var actual_spell_names: Array[String] = []
		for spell in vocation.spells:
			if spell == null:
				_check(false, "%s contains an empty spell entry." % vocation_id)
				continue
			actual_spell_names.append(spell.spell_name)
			_check(spell.effect_scene != null, "%s has no effect scene." % spell.spell_name)
		_check(
			actual_spell_names == EXPECTED_SPELLS[vocation_id] + SHARED_SPELLS,
			"%s has an incomplete or misordered spell list." % vocation_id
		)

	var player := load("res://entities/player/base/player_base.tscn").instantiate() as PlayerBase
	var enemy := load("res://entities/enemies/base/enemy_base.tscn").instantiate() as EnemyBase
	_check(player != null, "Could not instantiate PlayerBase.")
	_check(enemy != null, "Could not instantiate EnemyBase.")
	if player == null or enemy == null:
		_finish()
		return
	player.vocation_data = loaded_vocations.get("knight") as VocationData
	var skeleton := EnemyData.new()
	skeleton.enemy_id = "skeleton"
	skeleton.max_health = 500.0
	enemy.enemy_data = skeleton
	add_child(player)
	add_child(enemy)
	enemy.global_position = Vector2(16.0, 0.0)
	await get_tree().process_frame
	var health_before_cast := enemy.current_health
	var spell_caster := player.get_node("SpellCaster") as SpellCasterComponent
	_check(spell_caster != null, "PlayerBase has no SpellCasterComponent.")
	if spell_caster != null:
		_check(spell_caster.cast_by_name("exori"), "Knight could not cast Exori.")
	await get_tree().process_frame
	_check(enemy.current_health < health_before_cast, "Exori did not damage the nearby enemy.")

	var boss := load("res://entities/bosses/base/boss_base.tscn").instantiate() as BossBase
	_check(boss != null, "Could not instantiate BossBase.")
	if boss != null:
		boss.boss_data = load("res://entities/bosses/data/crowned_beholder.tres") as BossData
		add_child(boss)
		await get_tree().process_frame
		_check(boss.current_health == 1800.0, "BossData health was not applied.")
		boss.take_damage(800.0)
		await get_tree().physics_frame
		var phase_thresholds: Array[float] = []
		for phase in boss.boss_data.phases:
			phase_thresholds.append(phase.minimum_health_fraction)
		_check(
			boss.current_phase_index == 1,
			"Boss phase mismatch: index=%d health_fraction=%.3f thresholds=%s"
			% [boss.current_phase_index, boss.current_health / boss.base_max_health, str(phase_thresholds)]
		)
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _finish() -> void:
	if not _failed:
		print("Architecture smoke test passed.")
	get_tree().quit(1 if _failed else 0)
