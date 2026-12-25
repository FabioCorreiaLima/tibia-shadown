extends SceneTree
## The forge raises what the character wears and lists it at the smith.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	var inv: Node = root.get_node("PlayerInventory")
	var weapon := "espada_basica"
	inv.equipment = {"weapon": weapon}
	api.forge.apply({"upgrades": []})
	var before: int = inv.gear.totals()["attack"]
	var base := int(ItemDatabase.get_item(weapon).get("attack", 0))
	api.forge.apply({"upgrades": [{"itemKey": weapon, "tier": 2}], "rules": {"maxTier": 5, "costs": [4, 8, 12, 18, 25], "dust": [1, 2, 3, 4, 5], "chances": [100, 85, 70, 55, 40], "bonusPerTier": 0.1}})
	_check(api.forge.tier_of(weapon) == 2, "tier from the server")
	var expected := maxi(2, int(floor(base * 0.2)))
	_check(inv.gear.totals()["attack"] == before + expected, "forged weapon adds %d attack, got %d -> %d" % [expected, before, inv.gear.totals()["attack"]])
	_check(api.forge.bonus("nothing", 10) == 0, "unforged item adds nothing")

	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	api.forge.apply({"upgrades": [{"itemKey": weapon, "tier": 2}]})
	var listed := false
	for entry in town.windows.forge.forge_candidates():
		if entry["id"] == weapon and int(entry["tier"]) == 2:
			listed = true
	_check(listed, "worn weapon is a forge candidate at +2")
	town.open_npc("smith")
	await _frames(2)
	var forge_button: Button = town.find_child("ForgeButton", true, false)
	_check(forge_button != null, "the smith offers the forge")
	if forge_button != null:
		forge_button.pressed.emit()
		await _frames(3)
		var row_button: Button = town.find_child("Forge_%s" % weapon, true, false)
		_check(row_button != null and row_button.text == "Forjar", "each item has its button")
	api.forge.apply({"dust": 70, "upgrades": [], "rules": {"maxTier": 5, "costs": [300], "dust": [20], "chances": [100], "bonusPerTier": 0.1}})
	town.windows.forge.open_forge()
	await _frames(2)
	var forge_texts: Array = town.find_children("*", "Label", true, false).map(func(n: Node) -> String: return str(n.get("text")))
	_check("Seu pó: 70" in forge_texts, "the forge shows the dust the character has")
	_check(["300", "20", "100%"].all(func(t: String) -> bool: return t in forge_texts), "the price and the chance, got %s" % [forge_texts])
	_check("Ataque %d → %d" % [base, base + maxi(1, base / 10)] in forge_texts, "what the next level gives, got %s" % [forge_texts])
	api.forge.apply({"dust": 500, "upgrades": [{"itemKey": weapon, "tier": 1}], "rules": {"maxTier": 1, "costs": [300], "dust": [20], "chances": [100],
		"bonusPerTier": 0.1, "rarityBonus": {"uncommon": [5, 10], "rare": [10, 20]}, "rarityCosts": {"uncommon": {"gold": 2000, "dust": 300}, "rare": {"gold": 4000, "dust": 600}}}})
	inv.equipment_quality = {"weapon": {"rarity": "uncommon", "attack": 3, "defense": 0}}
	town.windows.forge.open_forge()
	await _frames(2)
	_check(town.find_child("Raise_%s" % weapon, true, false) != null, "an item at the highest tier can gain a rarity")
	var raise_texts: Array = town.find_children("*", "Label", true, false).map(func(n: Node) -> String: return str(n.get("text")))
	_check("Vira Raro e continua +1" in raise_texts and "4000" in raise_texts, "the next rarity and its price, got %s" % [raise_texts])
	_check("A peça passa a ter de 10% a 20% a mais que uma comum" in raise_texts, "what the next rarity gives")
	_check(api.forge.bonus(weapon, 40) == 4, "a tier adds 10%%, got %d" % api.forge.bonus(weapon, 40))
	inv.equipment_quality = {}
	_check(ErrorText.of("NOT_ENOUGH_GOLD") == "Você não tem ouro suficiente.", "error text in Portuguese")
	api.forge.apply({"upgrades": []})
	await _frames(2)
	if _failures.is_empty():
		print("FORGE_TEST_PASSED")
		quit(0)
	else:
		quit(1)
