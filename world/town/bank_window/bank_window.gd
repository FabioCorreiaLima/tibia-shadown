class_name BankWindow
extends TownWindow
## Bank window: shows the gold and the gems the server keeps.


func open_bank() -> void:
	var bank: Dictionary = _hub.open_modal("Banco", "", Vector2(480, 430))
	var body: VBoxContainer = bank["body"]
	var gold := IconCard.for_art("gold", str(PlayerInventory.gold()))
	gold.name = "BankInfo"
	gold.add_text("Ouro deste personagem")
	body.add_child(gold)
	var gems := IconCard.for_art("gem", str(maxi(ApiClient.gems, 0)))
	gems.add_text("Gemas da conta")
	body.add_child(gems)
	body.add_child(PixelUI.make_label("Tudo fica guardado no servidor. Não precisa depositar nem sacar.", 14, PixelUI.MUTED_TEXT, true))
