extends SceneTree
## The banker's windows: the gold in the bank with its interest, and the chests
## that open with keys.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/bank_test.gd

const BANK := {"rules": {"dailyPercent": 1, "dailyMax": 1000, "maxDays": 30}, "bank": 2500, "gold": 700, "interest": 0,
	"next": {"amount": 25}}
const CHESTS := {"keyChance": 30, "keyChancePerDanger": 6, "chests": {
	"bronze": {"title": "Baú de bronze", "key": "chave_de_bronze", "fromStageLevel": 1, "gold": [50, 150], "dust": [10, 30], "rarities": {"common": 60, "rare": 40}},
	"silver": {"title": "Baú de prata", "key": "chave_de_prata", "fromStageLevel": 30, "gold": [150, 400], "dust": [40, 100], "rarities": {"epic": 100}}}}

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
	var said: String = chests._on_opened({"found": {"item": "espada_basica", "gold": 90, "dust": 12}})
	chests._refresh()
	_check(said.contains("Espada Básica, 90 de ouro e 12 de pó"), "says what was inside, got %s" % said)
	_check(town.find_child("ChestPrize", true, false) != null, "shows the item that came out")
	var database: GDScript = load("res://items/item_database.gd")
	for key in ["chave_de_bronze", "chave_de_prata", "chave_de_ouro"]:
		_check(database.icon(key) != null, "%s has a picture" % key)
	if _failures == 0:
		print("BANK_TEST_PASSED")
	quit(mini(_failures, 1))
