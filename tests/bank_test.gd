extends SceneTree
## The banker's windows: the gold in the bank with its interest, and the chests
## that open with keys. Also what a lost answer leaves in the other windows.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/bank_test.gd

const BANK := {"rules": {"dailyPercent": 1, "dailyMax": 1000, "maxDays": 30}, "bank": 2500, "gold": 700, "interest": 0,
	"next": {"amount": 25}}
const CHESTS := {"chests": {
	"bronze": {"title": "Baú de bronze", "key": "chave_de_bronze", "fromStageLevel": 1, "keyChance": 30, "itemLevels": [1, 49], "gold": [50, 150], "dust": [10, 30], "rarities": {"common": 60, "rare": 40}},
	"silver": {"title": "Baú de prata", "key": "chave_de_prata", "fromStageLevel": 30, "keyChance": 30, "itemLevels": [50, 100], "gold": [150, 400], "dust": [40, 100], "rarities": {"epic": 100}}}}

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	var inv: Node = root.get_node("PlayerInventory")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var town := current_scene

	var bank: RefCounted = town.windows.bank
	bank.open_bank()
	await _frames(3)
	api.set_bank(BANK)
	bank._refresh()
	_check(api.gold == 700, "the wallet follows the bank's answer")
	var texts := _texts(bank._list)
	_check(texts.contains("Guardado: 2500") and texts.contains("rende +25 de ouro"), "shows the gold kept and what it earns, got %s" % texts)
	for button_name in ["Deposit", "DepositAll", "Withdraw", "WithdrawAll"]:
		var button: Button = town.find_child(button_name, true, false)
		_check(button != null and not button.disabled, "%s can be used" % button_name)
	_check(bank.typed_amount("1.500") == 1500 and bank.typed_amount("-3") == 0 and bank.typed_amount("abc") == 0, "reads the amount typed")
	town.find_child("Deposit", true, false).pressed.emit()
	_check(bank._result.text.contains("quanto ouro"), "asks for an amount")
	_check(bank.interest_text({"rules": BANK["rules"], "next": {"amount": 0}}).contains("Guarde 100 de ouro"), "says how much is needed to earn")

	town.find_child("BankAmount", true, false).text_changed.emit("75")
	bank._say("Você não tem ouro suficiente.")
	bank._refresh()
	_check(town.find_child("BankAmount", true, false).text == "75", "a refusal keeps the amount typed")

	inv.bag = [{"id": "espada_basica", "qty": 1}]
	api.forge_rules = {"maxTier": 10}
	api._leave_active_player()
	_check(inv.bag.is_empty() and api.forge_rules.is_empty(), "nothing of who left stays for the next character")
	town.windows.forge.open_forge()
	await _frames(3)
	_check(_texts(town.windows.forge._list).contains("Feche e abra"), "the forge says when it could not load, got %s" % _texts(town.windows.forge._list))
	town.windows.repair.open_repair()
	await _frames(3)
	_check(not _texts(town.windows.repair._list).contains("inteiro"), "the repair doesn't claim that all is well")
	var lost: Dictionary = api._wallet_api._revive_answer({"ok": false, "code": "REVIVE_USED"})
	_check(lost.ok, "a revive already paid brings the player back")

	api.chest_rules = CHESTS
	inv.bag = [{"id": "chave_de_prata", "qty": 2}]
	var chests: RefCounted = town.windows.chests
	chests.open_chests()
	await _frames(2)
	_check(town.find_child("OpenChest_bronze", true, false).disabled, "no key, no chest")
	_check(not town.find_child("OpenChest_silver", true, false).disabled, "the key opens its chest")
	texts = _texts(chests._list)
	_check(texts.contains("Item: Comum 60%, Raro 40%") and texts.contains("2/1"), "shows the odds and the keys, got %s" % texts)
	_check(texts.contains("fases até o nível 29") and texts.contains("fases de nível 30 ou mais"), "says where the keys fall, got %s" % texts)
	var found := {"item": "espada_basica", "gold": 90, "dust": 12, "quality": {"rarity": "epic", "attack": 3}}
	var said: String = chests.found_text(found)
	_check(said.contains("Espada Básica, 90 de ouro e 12 de pó"), "says what was inside, got %s" % said)
	await _check_chest_opening(town, chests, found)
	var database: GDScript = load("res://items/item_database.gd")
	for key in ["chave_de_madeira", "chave_de_ferro", "chave_de_bronze", "chave_de_prata", "chave_de_ouro", "chave_de_platina"]:
		_check(database.icon(key) != null, "%s has a picture" % key)
	if _failures == 0:
		print("BANK_TEST_PASSED")
	quit(mini(_failures, 1))


## The chest shakes, opens and shows the item; a refusal takes the show away.
func _check_chest_opening(town: Node, chests: RefCounted, found: Dictionary) -> void:
	(town.find_child("OpenChest_silver", true, false) as Button).pressed.emit()
	await _frames(4)
	_check(town.find_child("ChestOpening", true, false) == null, "a refused chest doesn't stay on the screen")
	_check(chests._result.visible, "and the window says why")

	# A server that says yes: built at run time, as a test script can't name the autoloads.
	var yes := GDScript.new()
	yes.source_code = """extends "res://autoload/api/bank_api.gd"
var found := {}
func open_chest(_chest: String) -> Dictionary: return {"ok": true, "data": {"found": found}}
"""
	yes.reload()
	var api := root.get_node("ApiClient")
	var real: RefCounted = api._bank_api
	api._bank_api = yes.new(api)
	api._bank_api.found = found
	(town.find_child("OpenChest_silver", true, false) as Button).pressed.emit()
	await _frames(4)
	var opened := town.find_child("ChestOpening", true, false)
	_check(opened != null and _texts(opened).contains("Espada Básica"), "the key opens the chest and shows what came out")
	_check(opened != null and _texts(opened).contains("Baú de prata"), "it is the chest that was picked")
	if opened != null:
		opened.queue_free()
	api._bank_api = real

	var show: CanvasLayer = load("res://world/town/chests_window/chest_opening.gd").new("silver", "Baú de prata", Color.WHITE)
	var asked := []
	show.again_pressed.connect(func(button: Button) -> void: asked.append(button))
	town.add_child(show)
	await _frames(2)
	var again := show.find_child("OpenAnother", true, false) as Button
	_check(again.disabled, "no button works before the chest opens")
	await show.reveal(found, 1)
	show.skip()
	await _frames(2)
	_check(_texts(show).contains("Espada Básica") and _texts(show).contains("Épico, nível 1"), "shows the item and its rarity, got %s" % _texts(show))
	_check(_texts(show).contains("+90") and _texts(show).contains("+12"), "shows the gold and the dust")
	_check((show.find_child("ChestPrizeIcon", true, false) as TextureRect).texture != null, "shows the picture of the item")
	_check(again.text == "Abrir outro (1)" and not again.disabled, "another key opens another chest")
	again.pressed.emit()
	_check(asked == [again], "asks for another chest")
	show.shake()
	await show.reveal(found, 0)
	show.skip()
	await _frames(2)
	_check(again.disabled, "without keys there is no other chest")
	(show.find_child("ChestBack", true, false) as Button).pressed.emit()
	await _frames(2)
	_check(not is_instance_valid(show), "Voltar closes it")
