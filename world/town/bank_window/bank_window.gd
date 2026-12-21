class_name BankWindow
extends RefCounted
## Bank window: deposit and withdraw gold.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


func open_bank(shell: Dictionary) -> void:
	shell["close"].call()
	var bank: Dictionary = _hub.open_modal("Banco", "", Vector2(480, 560))
	var body: VBoxContainer = bank["body"]
	var info := PixelUI.make_label("", 17, PixelUI.LIGHT_TEXT, true)
	info.name = "BankInfo"
	body.add_child(info)
	if PlayerInventory.bank_on_server():
		info.text = "Seu ouro fica guardado no servidor: %d ouro" % PlayerInventory.gold()
		body.add_child(PixelUI.make_label("Com a sua conta, nenhum ouro se perde, então não precisa depositar nem sacar.", 13, PixelUI.MUTED_TEXT, true))
		return
	var refresh := func() -> void:
		info.text = "Com você: %d ouro\nNo banco: %d ouro" % [PlayerInventory.gold(), PlayerInventory.bank_gold]
	refresh.call()
	body.add_child(PixelUI.make_label("O ouro do banco fica guardado e pode ser sacado a qualquer hora.", 13, PixelUI.MUTED_TEXT, true))
	for entry in [["Depositar 100", "Deposit100", func() -> void: PlayerInventory.deposit(100)],
			["Depositar tudo", "DepositAll", func() -> void: PlayerInventory.deposit(PlayerInventory.gold())],
			["Sacar 100", "Withdraw100", func() -> void: PlayerInventory.withdraw(100)],
			["Sacar tudo", "WithdrawAll", func() -> void: PlayerInventory.withdraw(PlayerInventory.bank_gold)]]:
		var btn := PixelUI.make_button(entry[0], Vector2(0, 44), str(entry[1]).begins_with("Deposit"))
		btn.name = entry[1]
		var action: Callable = entry[2]
		btn.pressed.connect(func() -> void:
			action.call()
			refresh.call()
		)
		body.add_child(btn)
