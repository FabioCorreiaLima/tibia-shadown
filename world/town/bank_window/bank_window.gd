class_name BankWindow
extends TownWindow
## Bank window: shows the gold the server keeps.


func open_bank() -> void:
	var bank: Dictionary = _hub.open_modal("Banco", "", Vector2(480, 560))
	var body: VBoxContainer = bank["body"]
	var balance := PixelUI.make_label("Seu ouro: %d" % PlayerInventory.gold(), 17, PixelUI.GOLD, false)
	balance.name = "BankInfo"
	body.add_child(PixelUI.with_icon("gold", balance))
	body.add_child(PixelUI.make_label("Seu ouro fica guardado no servidor. Nada se perde, então não precisa depositar nem sacar.", 13, PixelUI.MUTED_TEXT, true))
