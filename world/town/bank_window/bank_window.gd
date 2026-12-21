class_name BankWindow
extends TownWindow
## Bank window: shows the gold the server keeps.


func open_bank() -> void:
	var bank: Dictionary = _hub.open_modal("Banco", "", Vector2(480, 560))
	var body: VBoxContainer = bank["body"]
	var info := PixelUI.make_label("", 17, PixelUI.LIGHT_TEXT, true)
	info.name = "BankInfo"
	body.add_child(info)
	info.text = "Seu ouro fica guardado no servidor: %d ouro" % PlayerInventory.gold()
	body.add_child(PixelUI.make_label("Nenhum ouro se perde, então não precisa depositar nem sacar.", 13, PixelUI.MUTED_TEXT, true))
