class_name BankWindow
extends TownWindow
## Bank window: shows the gold the server keeps.


func open_bank() -> void:
	var bank: Dictionary = _hub.open_modal("Banco", "", Vector2(480, 560))
	var body: VBoxContainer = bank["body"]
	_add_balance(body, "gold", "BankInfo").text = _gold_text()
	body.add_child(PixelUI.make_label("Seu ouro fica guardado no servidor. Nada se perde, então não precisa depositar nem sacar.", 13, PixelUI.MUTED_TEXT, true))
