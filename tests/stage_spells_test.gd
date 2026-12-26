extends SceneTree
# Plays a stage as a knight and checks the spell choice and the talent tree:
# the gold bar opens a choice when full, spells can be learned and improved,
# the spell bar shows each spell, and the talent tree only keeps talents whose
# parent is owned.
# Run: godot --headless --path . --script res://tests/stage_spells_test.gd

var failures := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)

class _Dummy extends Node2D:
	var hits := 0
	func take_damage(_amount: float, _element := 0) -> float:
		hits += 1
		return 1.0

func _initialize() -> void:
	_run.call_deferred()

## Heals and buffs have slots of their own and are cast by themselves.
func _check_support(book, learn: Array) -> void:
	_check(learn.any(func(o): return o.spell.is_support()), "support is offered after the first attack")
	var heal: SpellData = load("res://abilities/spells/shared/exura.tres")
	var player = book.player
	var life: float = player.health_component.max_health
	_check(is_equal_approx(book.growth.at_star(heal, 1).heal_amount, life * heal.heal_share), "the heal is a share of the whole life")
	_check(is_equal_approx(book.growth.at_star(heal, 5).heal_amount, life * heal.heal_share * 1.6), "stars make the heal bigger")
	book.learn(heal)
	paused = false
	player.health_component.current_health = life * 0.9
	await create_timer(0.4).timeout
	_check(book.cooldown_seconds(heal.spell_name) == 0.0, "no heal with plenty of life")
	player.health_component.current_health = life * 0.3
	await create_timer(0.4).timeout
	_check(book.cooldown_seconds(heal.spell_name) > 0.0, "low life casts the heal by itself")
	_check_boons(book, player)
	_check(book.spell_offers().all(func(o): return o.kind != SpellUpgrade.Kind.LEARN or not o.spell.is_support()), "no fifth support spell")
	_check(book.spell_offers().any(func(o): return o.kind == SpellUpgrade.Kind.LEARN), "support takes no attack slot")


## The support that is always on: it counts from the moment it is learned.
func _check_boons(book, player) -> void:
	var damage: float = player.damage_multiplier
	for spell_name in ["utito_tempo", "utamo_tempo", "auto_loot"]:
		var spell: SpellData = load("res://abilities/spells/shared/%s.tres" % spell_name)
		book.learn(spell)
		_check(not book.caster.spells.is_empty() and book.cooldown_seconds(spell.spell_name) == 0.0, "%s is never cast" % spell_name)
	_check(is_equal_approx(player.damage_multiplier, damage * 1.2), "Utito Tempo: +20% damage")
	_check(is_equal_approx(player.stats.protection, 0.2), "Utamo Tempo: 20% less damage taken")
	_check(is_equal_approx(player.get_node("PickupArea").scale.x, 1.5), "Auto Loot reaches further")
	book._set_star("utito tempo", 5)
	book._set_star("utamo tempo", 5)
	_check(is_equal_approx(player.damage_multiplier, damage * 2.0), "five stars double the damage")
	_check(absf(player.stats.protection - (1.0 - pow(0.8, 5.0))) < 0.001, "each star keeps 20% of what is left away")
	var life: float = player.health_component.current_health
	player.apply_damage(10.0)
	_check(absf(life - player.health_component.current_health - 10.0 * pow(0.8, 5.0)) < 0.01, "and the blows come softer")


## The companion stays while the spell is learned and hits who is near.
func _check_companion(book, player: Node2D) -> void:
	var dummy := _Dummy.new()
	dummy.add_to_group(&"companion_dummy")
	current_scene.add_child(dummy)
	dummy.global_position = player.global_position + Vector2(60, 0)
	book._show_always_on(load("res://abilities/spells/shared/utevo_res.tres"))
	var companion = book.companion
	companion.target_group = &"companion_dummy"
	await create_timer(3.0).timeout
	_check(dummy.hits >= 1, "the companion goes and hits (%d)" % dummy.hits)
	book._show_always_on(load("res://abilities/spells/shared/utevo_gran_res.tres"))
	_check(book.companion != companion and book.companion.position == companion.position, "the supreme one takes its place")
	book.companion.queue_free()
	dummy.free()


## A field goes with the player and hurts whoever is near once a second.
func _check_field(player: Node2D) -> void:
	var field: SpellData = load("res://abilities/spells/knight/laminas_em_volta.tres")
	var dummy := _Dummy.new()
	# A group of its own, so the other attacks of the player leave it alone.
	dummy.add_to_group(&"field_dummy")
	current_scene.add_child(dummy)
	dummy.global_position = player.global_position + Vector2(40, 0)
	var effect := field.effect_scene.instantiate()
	effect.configure(field, player, dummy, &"field_dummy")
	current_scene.add_child(effect)
	await create_timer(2.3).timeout
	_check(dummy.hits == 3, "a field hurts at once and then every second (%d)" % dummy.hits)
	dummy.global_position = player.global_position + Vector2(400, 0)
	await create_timer(1.0).timeout
	_check(dummy.hits == 3 and effect.global_position == player.global_position, "out of the field nobody is hurt")
	effect.free()
	dummy.free()


## The attack with every star and the support of the list: the supreme one takes its slot.
func _check_supreme(um: Node, book) -> void:
	var from: SpellData = load("res://abilities/spells/knight/exori.tres")
	var supreme: SpellData = load("res://abilities/spells/knight/furacao_de_aco.tres")
	_check(not book.vocation_spells().has(supreme), "a supreme spell is not offered as a new one")
	book.learn(from)
	var ready := func() -> Array: return book.supreme_offers().filter(func(o: SpellUpgrade) -> bool: return o.spell == supreme)
	_check(ready.call().is_empty(), "no supreme spell with one star")
	var partner: String = supreme.evolves_with.spell_name
	var star: int = book.stars[partner]
	book.stars.erase(partner)
	book._set_star(from.spell_name, book.last_star(from))
	_check(ready.call().is_empty(), "nor without the support it asks for")
	book.stars[partner] = star
	var slots: int = book.learned_spells(false).size()
	var offers: Array = ready.call()
	_check(offers.size() == 1 and offers[0].stars_now == 4 and offers[0].stars_next == 5 and offers[0].stars_max == 5, "the supreme one is the fifth star")
	_check(um.pick_upgrades()[0].kind == SpellUpgrade.Kind.EVOLVE, "a supreme spell is always the first card")
	var before: SpellData = book._copies[from.spell_name]
	book.apply_upgrade(offers[0])
	_check(book.rank(from.spell_name) == 0 and book.rank(supreme.spell_name) == 5, "it takes the place of the attack")
	_check(book.learned_spells(false).size() == slots, "and its slot")
	_check(book._copies[supreme.spell_name].damage / supreme.cooldown > before.damage / before.cooldown * 1.5, "and is much stronger")
	_check(ready.call().is_empty() and book.spell_offers().all(func(o: SpellUpgrade) -> bool: return o.spell != from and o.spell != supreme), "neither comes back to the cards")
	_check(book.spell_named(from.spell_name) == from, "the statistics still know the attack")


## A whole stage of choices, every time the bar can fill: three cards, always.
func _check_always_three(um: Node) -> void:
	var before = um.spell_book
	for run in 6:
		var book = load("res://abilities/base/stage_spell_book.gd").new()
		um.add_child(book)
		book.setup(before.player)
		book.set_process(false)
		um.spell_book = book
		for i in um.MAX_CHARGES:
			var cards: Array = um.pick_upgrades()
			var names := {}
			for card in cards:
				names[card.spell.spell_name] = true
			_check(names.size() == 3, "run %d, choice %d: three different spells (%d)" % [run, i + 1, names.size()])
			if not cards.is_empty():
				book.apply_upgrade(cards.pick_random())
		if is_instance_valid(book.companion):
			book.companion.free()
		book.free()
	um.spell_book = before


## A field is there without anyone near, never waits and grows the moment it gets a star.
func _check_field_always_on(book, player: Node2D) -> void:
	var field: SpellData = load("res://abilities/spells/sorcerer/punhos_de_forca.tres")
	book.learn(field)
	var radius: float = book._copies[field.spell_name].area_radius
	await create_timer(1.0).timeout
	var shown = player.get_node_or_null("Field")
	_check(shown != null and is_equal_approx(shown._radius, radius), "the field is up")
	_check(book.cooldown_seconds(field.spell_name) == 0.0, "and shows no wait")
	for star in [2, 3]:
		book._set_star(field.spell_name, star)
	await create_timer(1.0).timeout
	_check(is_instance_valid(shown) and shown._radius > radius * 1.15, "the third star opens it up at once")
	var casts := current_scene.get_children().filter(func(c: Node) -> bool: return c is SpellEffect and c.spell_data.spell_name == field.spell_name)
	_check(casts.size() == 1, "one field at a time (%d)" % casts.size())


## What the list gives, for every vocation: the same support and as many supreme spells.
func _check_even_classes() -> void:
	for id: String in ["knight", "paladin", "sorcerer", "druid"]:
		var vocation: VocationData = load("res://entities/player/vocations/%s.tres" % id)
		var fields := vocation.spells.filter(func(s: SpellData) -> bool: return s.cast_type == SpellData.CastType.FIELD and s.has_stars())
		var shared := vocation.spells.filter(func(s: SpellData) -> bool: return s.is_support() and s.has_stars())
		var supremes := vocation.spells.filter(func(s: SpellData) -> bool: return s.is_supreme())
		_check(fields.size() == 1 and fields[0].element == SpellData.Element.PHYSICAL, "%s: one physical field" % id)
		_check(shared.size() == 10 and supremes.size() == 8, "%s: ten support spells and eight supremes (%d, %d)" % [id, shared.size(), supremes.size()])
		for supreme: SpellData in supremes:
			_check(vocation.spells.has(supreme.evolves_from) and shared.has(supreme.evolves_with), "%s: %s grows from its own spells" % [id, supreme.display_name])


func _run() -> void:
	await process_frame
	var tree_script = load("res://abilities/talents/talent_tree.gd")
	_check(tree_script.nodes().size() == 17, "17 talent nodes")
	_check(tree_script.sanitize(["vigor", "ghost", "quick_cast"], 30) == ["vigor"], "sanitize drops unknown and orphan talents")
	_check(tree_script.block_reason("weapon_mastery", [], 30) == "parent", "child needs its parent")
	_check(tree_script.block_reason("weapon_mastery", ["vigor"], 30) == "", "child opens after parent")
	for n in tree_script.nodes():
		_check(tree_script.icon_for(str(n["id"])) != null, "icon for " + str(n["id"]))

	root.get_node("ClassManager").set_class("knight")
	root.get_node("SaveManager").set_class_stat("knight", "level", 12)
	change_scene_to_file("res://world/arena/main.tscn")
	await create_timer(1.0).timeout
	var um = current_scene.get_node("UpgradeManager")
	var book = um.spell_book
	_check(book != null, "stage has a spell book")
	_check(book.learned().is_empty(), "starts with no spell")
	_check(not um.pick_upgrades().is_empty() and um.pick_upgrades().all(func(u): return u is SpellUpgrade and u.kind == SpellUpgrade.Kind.LEARN),
		"the first choice teaches a spell")
	await create_timer(3.0).timeout
	_check(book.caster.spells.is_empty() and current_scene.get_children().all(func(c): return not c is SpellEffect), "no spell comes out before the first choice")
	book.learn(load("res://abilities/spells/knight/exori_hur.tres"))
	_check(book.slot_count(false) == 4 and book.slot_count(true) == 4, "four attack slots and four of support")
	_check(um.MAX_CHARGES == 38, "bar fills up to 38 times")
	_check(um.pick_upgrades().size() == 3, "three choices")
	var first: String = book.learned()[0]
	var target: int = um.charge_target()
	for i in target:
		root.get_node("GameEvents").emit_experience_vial_collected(1)
	await process_frame
	_check(um.charges_used == 1, "full bar opens a choice")
	_check(paused, "choice pauses the stage")
	var offers: Array = book.spell_offers()
	# Only the list's spells (with stars) in a stage: no old upgrades.
	_check(book.vocation_spells().all(func(s): return s.has_stars()), "stage spells all come from the list")
	_check(um.pick_upgrades().all(func(u): return u is SpellUpgrade and u.spell.has_stars()), "choices are only spells of the list")
	var cam: Camera2D = current_scene.get_viewport().get_camera_2d()
	_check(cam != null and cam.zoom.x > 1.0 and cam.zoom.x < 2.0, "stage camera zoom is set")
	var learn = offers.filter(func(o): return o.kind == SpellUpgrade.Kind.LEARN)
	var stars = offers.filter(func(o): return o.kind == SpellUpgrade.Kind.STAR)
	_check(learn.size() > 0, "offers a new spell")
	# Exori Hur follows the list's stars: +1 shot, +10% speed, +20% speed and damage, +1 shot.
	_check(book.learned_spells(false).size() == 1 and book.learned_spells(false)[0].spell_name == first, "the choice shows the learned spell in a slot")
	_check(stars.size() == 1,
		"a spell with stars offers only its next star")
	_check(stars.size() == 1 and stars[0].description.begins_with("+1 disparo adicional") and stars[0].stars_now == 1 and stars[0].stars_next == 2, "star 2 shows the list's text and the star flow")
	var base: SpellData = book._source[first]
	book.apply_upgrade(stars[0])
	_check(book.rank(first) == 2, "rank goes up")
	_check(book._copies[first].projectile_count == 2, "star 2 adds a shot")
	for i in 2:
		var next_star = book.spell_offers().filter(func(o): return o.kind == SpellUpgrade.Kind.STAR and o.spell == base)
		_check(next_star.size() == 1, "offers star %d" % (i + 3))
		if next_star.size() == 1:
			book.apply_upgrade(next_star[0])
	var top: SpellData = book._copies[first]
	_check(book.rank(first) == 4, "reaches star 4")
	_check(top.projectile_count == 2, "one extra shot at star 4")
	_check(is_equal_approx(top.projectile_speed, base.projectile_speed * 1.3), "+10% and +20% shot speed")
	_check(is_equal_approx(top.damage, base.damage * 1.2), "+20% damage at star 4")
	_check(book.spell_offers().filter(func(o): return o.spell == base).is_empty(), "after star 4 comes only the supreme one")
	# star sums of other spells of the list
	var amp: SpellData = load("res://abilities/spells/knight/exori_amp_kor.tres")
	var amp_top: SpellData = book.growth.at_star(amp, 5)
	_check(amp_top.chain_jumps == amp.chain_jumps + 2, "Exori Amp Kor: +2 hits")
	_check(is_equal_approx(amp_top.cooldown, amp.cooldown - 2.0), "Exori Amp Kor: -2 s")
	_check(is_equal_approx(amp_top.damage, amp.damage * 1.45), "Exori Amp Kor: +15% and +30% damage")
	var flam: SpellData = load("res://abilities/spells/sorcerer/exevo_gran_mas_flam.tres")
	_check(is_equal_approx(book.growth.at_star(flam, 5).damage, flam.damage * 1.5), "Exevo Gran Mas Flam: +5+10+15+20%")
	await _check_support(book, learn)
	# the extra shots leave the caster as separate effects
	var effects_before := current_scene.get_children().filter(func(c): return c is SpellEffect).size()
	var shot: SpellData = book._copies[first]
	book.caster._cooldown_remaining.erase(shot.spell_name)
	var enemy := Node2D.new()
	enemy.add_to_group(&"enemy")
	current_scene.add_child(enemy)
	enemy.global_position = current_scene.get_node("%Player").global_position + Vector2(200, 0)
	book.caster.cast_spell(shot, enemy)
	var effects_after := current_scene.get_children().filter(func(c): return c is SpellEffect).size()
	_check(effects_after - effects_before == 2, "star 4 Exori Hur fires two shots")
	var wait: float = book.cooldown_seconds(first)
	book._set_star(first, book.rank(first))
	_check(wait > 0.0 and is_equal_approx(book.cooldown_seconds(first), wait), "a better copy of the spell keeps the wait")
	enemy.queue_free()
	book.apply_upgrade(learn.filter(func(o): return not o.spell.is_support())[0])
	_check(book.learned_spells(false).size() == 2, "learned a second attack")
	print("spells: ", book.learned(), " ranks ", book.learned().map(func(k): return book.rank(k)))
	_check_even_classes()
	_check_supreme(um, book)
	_check_always_three(um)
	# close the choice and check the top bar and the revive flow
	for c in um.get_children():
		if c.has_signal("upgrade_selected"):
			c.queue_free()
	paused = false
	# No more choices: one opening on its own would pause the seconds measured below.
	um.charges_used = um.MAX_CHARGES
	await process_frame
	await process_frame
	await _check_field(current_scene.get_node("%Player"))
	await _check_field_always_on(book, current_scene.get_node("%Player"))
	await _check_companion(book, current_scene.get_node("%Player"))
	var hud := current_scene.get_node_or_null("GameHUD")
	_check(hud != null, "stage has the HUD")
	var bar: Node = hud.find_child("SpellBar", true, false) if hud != null else null
	_check(bar != null and bar.get_child_count() == book.learned().size(), "spell icons sit in the top panel")
	var player = current_scene.get_node("%Player")
	var health = player.health_component
	# A vida tem uma fonte só: o jogador lê e escreve no HealthComponent.
	_check(player.current_health == health.current_health, "player life reads the HealthComponent")
	_check(player.base_max_health == health.max_health, "player max life reads the HealthComponent")
	var life_before: float = health.current_health
	var hit: float = player.take_damage(5.0 + player.base_defense + player.bonus_defense)
	_check(is_equal_approx(health.current_health, life_before - hit), "take_damage lowers the HealthComponent")
	_check(is_equal_approx(player.heal(hit), hit) and is_equal_approx(health.current_health, life_before), "heal raises the HealthComponent")
	var saves: Node = root.get_node("SaveManager")
	var level_before: Variant = saves.get_class_stat("knight", "level", 1)
	var hunt = current_scene.get_node("ExperienceManager")
	for i in 30:
		hunt.increment_experience(1.0)
	_check(hunt.current_level > 1 and saves.get_class_stat("knight", "level", 1) == level_before, "the vials of a hunt don't change the level of the character")
	paused = false
	var lives = current_scene.get_node("StageLives")
	for left in [1, 0]:
		health.damage(health.current_health + 10.0)
		await process_frame
		await process_frame
		_check(not paused and health.current_health == health.max_health, "a heart brings the player back at once")
		_check(lives.hearts == left and hud.find_child("Hearts", true, false).get_children().filter(func(h): return not h.is_queued_for_deletion()).size() == left, "a fall takes a heart")
	health.damage(health.current_health + 10.0)
	await process_frame
	var popup: Node = null
	for c in lives.get_children():
		if c.has_signal("revived"):
			popup = c
	_check(popup != null, "with no heart left, the revive window")
	_check(paused, "revive window pauses the stage")
	if popup != null:
		popup.revived.emit()
	await process_frame
	_check(not paused, "revive resumes the stage")
	_check(is_instance_valid(player) and health.current_health == health.max_health, "revive restores full life")
	health.damage(health.current_health + 10.0)
	await process_frame
	await process_frame
	_check(not is_instance_valid(player) and current_scene.find_children("*", "", true, false).any(func(n): return n.has_method("set_defeat")), "after the gems, a fall loses the stage")
	if failures == 0:
		print("STAGE_SPELLS_TEST_PASSED")
	else:
		print("STAGE_SPELLS_TEST_FAILED ", failures)
	quit(1 if failures > 0 else 0)
