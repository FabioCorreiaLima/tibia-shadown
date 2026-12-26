extends SceneTree
## Checks the pixel-art effects: every spell's sheets exist, a hurt enemy gets
## the mark of the element, no two attacks of a class look alike, a shield answers a blow, everything leaves the
## scene, and every stage has a portal and every boss an arrival.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/spell_looks_test.gd
## Prints "SPELL_LOOKS_TEST_PASSED" and exits 0 on success.

const FOLDERS := ["knight", "paladin", "sorcerer", "druid", "shared", "bosses", "enemies"]
const CLASSES := ["knight", "paladin", "sorcerer", "druid"]
const LASTING_KEYS := ["shield", "status", "mark"]
const SHEET_KEYS := ["projectile", "piece", "hit", "strike", "ring", "center", "aura", "plus", "flash", "ground", "link", "base", "orbit", "field"]

var _failures := 0
var _looks: GDScript
var _visuals: GDScript
var _portals: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_looks = load("res://abilities/base/spell_looks.gd")
	_visuals = load("res://abilities/base/spell_visuals.gd")
	_portals = load("res://effects/portal_effects.gd")
	_check_sheets()
	_check_no_twins()
	_check_portals()
	await _check_every_attack()
	await _check_scene()
	if _failures == 0:
		print("SPELL_LOOKS_TEST_PASSED")
	quit(mini(_failures, 1))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("SPELL_LOOKS_TEST_FAILED: ", what)


func _check_sheets() -> void:
	var spells := 0
	for folder in FOLDERS:
		var dir := "res://abilities/spells/%s/" % folder
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".tres"):
				continue
			spells += 1
			var look: Dictionary = _looks.of(load(dir + file))
			for key in SHEET_KEYS:
				if look.has(key):
					_check(ResourceLoader.exists(_visuals.sheet_path(look, look[key])), "%s: falta %s" % [file, look[key]])
			for key in LASTING_KEYS:
				if look.has(key):
					for part in ["start", "loop", "end"] if key != "shield" else ["raise", "bubble", "break", "hit"]:
						_check(ResourceLoader.exists("%s%s_%s.png" % [_visuals.SHARED_DIR, look[key], part]), "%s: falta %s_%s" % [file, look[key], part])
			if look.has("fuse"):
				_check(ResourceLoader.exists(_portals.path(look["fuse"])), "%s: falta %s" % [file, look["fuse"]])
	_check(spells > 100, "achou as magias (%d)" % spells)
	for sheet in _looks.ENDINGS.values() + _visuals.WINDUPS.values() + [_visuals.DEFAULT_WINDUP]:
		_check(ResourceLoader.exists(_visuals.sheet_path({}, sheet)), "falta " + sheet)


## The attacks and fields a player picks from in a stage: [path, look, the path of what it takes the place of].
func _stage_attacks(folder: String) -> Array:
	var attacks := []
	for file in DirAccess.get_files_at("res://abilities/spells/%s/" % folder):
		if file.ends_with(".tres"):
			var spell: Resource = load("res://abilities/spells/%s/%s" % [folder, file])
			if (spell.has_stars() or spell.is_supreme()) and spell.damage > 0.0:
				var from: String = spell.evolves_from.resource_path.get_file().trim_suffix(".tres") if spell.is_supreme() else ""
				attacks.append([folder + "/" + file.trim_suffix(".tres"), _looks.of(spell), folder + "/" + from])
	return attacks


## Each attack of a class has a movement or a projectile of its own. A supreme one may
## fly as the attack it replaces does: they are never there together.
func _check_no_twins() -> void:
	for folder in CLASSES:
		var seen := {}
		var replaced := {}
		for attack in _stage_attacks(folder):
			replaced[attack[0]] = attack[2]
		for attack in _stage_attacks(folder):
			var look: Dictionary = attack[1]
			_check(look.has("pattern") or look.has("projectile") or look.has("strike") or look.has("orbit"), "%s não tem desenho próprio" % attack[0])
			for key in ["pattern", "projectile", "hit", "orbit"]:
				var mine := "%s %s" % [key, look.get(key, "")]
				# The same movement with other drawings is another blow.
				if key == "pattern":
					mine += " %s %s" % [look.get("piece", ""), look.get("base", "")]
				if look.has(key):
					_check(not seen.has(mine) or attack[2] == seen[mine] or replaced.get(seen[mine]) == attack[0], "%s é igual a %s (%s)" % [attack[0], seen.get(mine), mine])
				seen[mine] = attack[0]


## Every one of them plays and leaves nothing behind.
func _check_every_attack() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var caster := _entity(world, Vector2.ZERO)
	var enemy := _entity(world, Vector2(60, 0))
	enemy.add_to_group("enemy")
	for folder in CLASSES:
		for attack in _stage_attacks(folder):
			_cast(attack[0], world, caster, enemy)
	await process_frame
	_check(world.get_child_count() > 60, "os golpes aparecem (%d)" % world.get_child_count())
	# A field stays for eight seconds.
	await create_timer(9.0).timeout
	var left := world.get_children().filter(func(n: Node) -> bool: return n != caster and n != enemy)
	_check(left.is_empty(), "os golpes saem da cena (%d ficaram)" % left.size())
	world.free()


func _check_portals() -> void:
	var registry: GDScript = load("res://world/stages/stage_registry.gd")
	for stage in registry.all():
		var theme: String = registry.portal_theme(stage["id"])
		_check(theme in _portals.THEMES and theme == registry.portal_theme(stage["scene"]), "cor do portal de " + stage["id"])
	for theme in _portals.THEMES:
		for sheet in ["rune_circle", "teleport", "rune_1", "rune_2", "rune_3"]:
			_check(ResourceLoader.exists(_portals.path("%s_%s" % [theme, sheet])), "falta %s_%s" % [theme, sheet])
	for look in _portals.ARRIVALS.values() + [_portals.DEFAULT_ARRIVAL]:
		for sheet in [look["rift"] + "_rift_open", look["rift"] + "_rift_close", look["spawn"] + "_spawn_warning", look["spawn"] + "_spawn_pop"]:
			_check(ResourceLoader.exists(_portals.path(sheet)), "falta " + sheet)


func _check_scene() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var caster := _entity(world, Vector2.ZERO)
	var enemy := _entity(world, Vector2(40, 0))
	enemy.add_to_group("enemy")
	_cast("sorcerer/exevo_gran_mas_flam", world, caster, enemy)
	_visuals.on_caster(caster, {"cls": "sorcerer", "shield": "arcane"}, 5.0)
	_cast("sorcerer/punhos_de_forca", world, caster, enemy)
	await process_frame
	await process_frame
	_check(enemy.has_node("Lasting_burn"), "o inimigo ferido pelo fogo fica marcado")
	_check(not caster.has_node("Lasting_burn"), "quem lançou não fica marcado")
	_check(caster.has_node("Field"), "o campo cerca quem lançou")
	var shield: Node = caster.get_node_or_null("Lasting_arcane")
	_check(shield != null, "o escudo subiu")
	if shield != null:
		caster.apply_damage(5.0)
		_check(shield.get_child_count() == 1, "o escudo brilha ao levar um golpe")
	var boss: Node2D = load("res://entities/bosses/base/boss_base.tscn").instantiate()
	boss.boss_data = load("res://entities/bosses/boss_registry.gd").all()[0]
	world.add_child(boss)
	boss.arrive()
	_check(boss.modulate.a == 0.0 and not boss.is_physics_processing(), "o chefe espera a fenda abrir")
	await create_timer(1.4).timeout
	_check(boss.modulate.a == 1.0 and boss.is_physics_processing(), "o chefe apareceu e se mexe")
	boss.free()
	await create_timer(1.6).timeout
	_check(not enemy.has_node("Lasting_burn"), "a marca vai embora")
	var left := world.get_children().filter(func(n: Node) -> bool: return n is AnimatedSprite2D)
	_check(left.is_empty(), "os efeitos saem da cena (%d ficaram)" % left.size())


func _entity(world: Node, at: Vector2) -> Node2D:
	var entity: Node2D = load("res://core/entity_base.gd").new()
	entity.position = at
	entity.base_max_health = 50000.0
	world.add_child(entity)
	return entity


func _cast(path: String, world: Node, caster: Node2D, target: Node2D) -> void:
	var spell: Resource = load("res://abilities/spells/%s.tres" % path)
	var effect: Node2D = spell.effect_scene.instantiate()
	effect.configure(spell, caster, target, &"enemy")
	world.add_child(effect)
