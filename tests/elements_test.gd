extends SceneTree
## The elements: what monsters and bosses resist and fear, what the gear protects
## from, what the windows say about it, and that no vocation is left behind.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/elements_test.gd
## Prints "ELEMENTS_TEST_PASSED" and exits 0 on success.

const FIRE := DamageCalculator.Element.FIRE
const ICE := DamageCalculator.Element.ICE
const VOCATIONS := ["knight", "paladin", "sorcerer", "druid"]
## How far apart the vocations may be, as shares of their damage.
const AVERAGE_GAP := 0.01
const STAGE_GAP := 0.13
const BOSS_GAP := 0.35

var _failures: Array[String] = []
## Loaded once the autoloads it uses exist.
var _creatures: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	# Nobody listens on this port, so the items are the ones that ship with the game.
	root.get_node("ApiClient").base_url = "http://127.0.0.1:9"
	await process_frame
	ItemDatabase.use_bundled_file()
	_creatures = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	_check_monster()
	_check_gear()
	_check_items()
	_check_balance()
	_check_weapon()
	await _check_blow()
	for failure in _failures:
		printerr("ELEMENTS_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("ELEMENTS_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_monster() -> void:
	for entry: Dictionary in _creatures.roster_by_id().values():
		_check(EnemyNature.KINDS.has(StringName(str(entry["nature"]))), "%s has a nature" % entry["id"])
	var frost: Node = load("res://entities/enemies/scenes/animated_enemy.tscn").instantiate()
	var entry: Dictionary = _creatures.roster_by_id()["iceslime"]
	frost.configure(entry, _creatures.frames_for(entry["family"]), StageBalance.new(1, [entry] as Array[Dictionary]))
	_check(frost.attack_element == ICE, "an ice monster hits with ice")
	_check(frost.stats.resistance_to(ICE) > 0.0 and frost.stats.resistance_to(FIRE) < 0.0, "it resists ice and fears fire")
	frost.free()
	for stage: Dictionary in StageRegistry.all():
		var boss: BossData = BossRegistry.for_stage(stage)
		if boss != null:
			_check(not Elements.names_in(boss.resistances, true).is_empty(), "%s fears something" % boss.display_name)


func _check_gear() -> void:
	root.get_node("ClassManager").set_class("knight")
	root.get_node("SaveManager").set_class_stat("knight", "level", 400)
	var inventory: Node = root.get_node("PlayerInventory")
	inventory.equipment = {"trinket": "tocha_acesa"}
	_check(is_equal_approx(inventory.gear.resistances()[FIRE], 0.05), "the torch protects from fire: %s" % inventory.gear.resistances())
	inventory.equipment = {"trinket": "tocha_acesa", "amulet": "amuleto_da_terra"}
	_check(is_equal_approx(inventory.gear.resistances()[FIRE], 0.02), "a piece that burns takes part of it away")
	inventory.equipment = {"trinket": "tocha_acesa", "shield": "escudo_de_escamas_de_dragao", "ring": "anel_de_plasma_vermelho",
		"backpack": "mochila_demoniaca", "amulet": "amuleto_de_plasma_vermelho"}
	_check(is_equal_approx(inventory.gear.resistances()[FIRE], inventory.gear.MAX_RESISTANCE), "never more than the limit: %s" % inventory.gear.resistances())


## The basic attack has the element of the weapon, or of the arrow, and the skill adds damage.
func _check_weapon() -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	inventory.equipment = {}
	var plain: float = inventory.gear.combat_bonuses()["damage_multiplier"]
	_check(inventory.gear.weapon_element() == DamageCalculator.Element.PHYSICAL, "bare hands are physical")
	inventory.equipment = {"weapon": "machado_de_fogo", "trinket": "tocha_acesa"}
	_check(inventory.gear.weapon_element() == FIRE, "the fire axe burns")
	var axe: float = float(ItemDatabase.get_item("machado_de_fogo")["attack"]) * 0.02
	_check(is_equal_approx(inventory.gear.combat_bonuses()["damage_multiplier"], plain + axe + 0.01), "each skill point is 1% more damage")
	_check(ItemDatabase.skill("tocha_acesa") == 1 and ItemDatabase.skill("faca") == 0, "the skill of a piece")
	root.get_node("ClassManager").set_class("paladin")
	root.get_node("SaveManager").set_class_stat("paladin", "level", 400)
	inventory.equipment = {"weapon": "arco_basico", "ammo": "flecha_congelada"}
	_check(inventory.gear.weapon_element() == ICE, "the arrow gives the element of the bow")
	root.get_node("ClassManager").set_class("knight")
	var enemy := EnemyBase.new()
	enemy.nature = &"fire"
	var health := HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = 100.0
	enemy.add_child(health)
	health.set_parent_entity(enemy)
	health.current_health = 100.0
	HealthComponent.hit(enemy, 10.0, FIRE)
	_check(is_equal_approx(health.current_health, 91.5), "a fire monster resists the fire axe: %s" % health.current_health)
	HealthComponent.hit(enemy, 10.0, ICE)
	_check(is_equal_approx(health.current_health, 80.0), "and suffers with ice: %s" % health.current_health)
	enemy.free()


func _check_items() -> void:
	var trinkets := {}
	for id in ItemDatabase.all_ids():
		var item := ItemDatabase.get_item(id)
		_check(item.has("protection") == item.has("protects"), "%s says the element of its protection" % id)
		_check(not item.has("element") or Elements.KEYS.has(item["element"]), "%s has a known element" % id)
		for key: String in item.get("protects", {}):
			_check(Elements.KEYS.has(key), "%s: %s is an element" % [id, key])
			if item["type"] == "trinket":
				trinkets[key] = id
	_check(trinkets.size() == Elements.KEYS.size() - 1, "one trinket for each element but the physical")
	_check(ItemDatabase.key_stat("tocha_acesa").contains("habilidade") and Elements.shares_text({"ice": -3, "fire": 5}) == "Fogo 5%, Gelo -3%", "the text of the shares")


## The spells of a vocation against every monster and boss: nobody gains much more than the others.
func _check_balance() -> void:
	var totals := {}
	for vocation: String in VOCATIONS:
		totals[vocation] = 0.0
	var stages := 0
	for stage: Dictionary in StageRegistry.all():
		if str(stage["scene"]).is_empty():
			continue
		stages += 1
		var resistances := []
		for entry in _creatures.roster_of(load(_creatures.PROFILE_PATH % stage["id"])):
			resistances.append(EnemyNature.KINDS[StringName(str(entry["nature"]))]["resistances"])
		var gains := _gains(resistances)
		for vocation: String in VOCATIONS:
			totals[vocation] += gains[vocation]
		_check(_gap(gains) <= STAGE_GAP, "%s is fair to all: %s" % [stage["title"], gains])
		var boss: BossData = BossRegistry.for_stage(stage)
		if boss != null:
			_check(_gap(_gains([boss.resistances])) <= BOSS_GAP, "%s is fair to all: %s" % [boss.display_name, _gains([boss.resistances])])
	_check(_gap(totals) / stages <= AVERAGE_GAP, "the vocations are even over the stages: %s" % totals)


## vocation -> how much of its damage it keeps against these, on average.
func _gains(foes: Array) -> Dictionary:
	var gains := {}
	for vocation: String in VOCATIONS:
		var power := 0.0
		var kept := 0.0
		for spell in _spells(vocation):
			for foe: Dictionary in foes:
				var hit := spell.damage / spell.cooldown
				power += hit
				kept += DamageCalculator.resist(hit, foe.get(spell.element, 0.0))
		gains[vocation] = kept / power
	return gains


## Every spell of a vocation, as the server hands them out.
func _spells(vocation: String) -> Array[SpellData]:
	var dir := "res://abilities/spells/%s/" % vocation
	var spells: Array[SpellData] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			spells.append(load(dir + file))
	return spells


func _gap(gains: Dictionary) -> float:
	return gains.values().max() - gains.values().min()


## A monster's blow on the character, with and without the gear for it.
func _check_blow() -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	inventory.equipment = {"trinket": "tocha_acesa"}
	var player: Node = load("res://entities/player/scenes/player.tscn").instantiate()
	player.town_mode = true
	root.add_child(player)
	await process_frame
	var animated: GDScript = load("res://entities/enemies/scenes/animated_enemy.gd")
	var lost := func(element: int) -> float:
		var before: float = player.health_component.current_health
		animated.strike(player, 10.0, element, "Orc")
		return before - player.health_component.current_health
	var ice: float = lost.call(ICE)
	var fire: float = lost.call(FIRE)
	_check(ice > 0.0 and is_equal_approx(fire, ice * 0.95), "the torch softens fire (%.2f) and not ice (%.2f)" % [fire, ice])
	player.free()
