class_name MarketScreen
extends OverlayPanel
## Mercado: loja fixa do jogo + anúncios de outros jogadores.

var gold_label: Label


func _build_content() -> void:
	title_label.text = "Mercado"
	gold_label = UI.label(content, "", Rect2(0, 0, 900, 60), 44, UI.C_TEXT)
	make_list()
	refresh()


func refresh() -> void:
	clear_list()
	var d := GameState.current()
	gold_label.text = "Ouro: %s" % UI.fmt_num(d["gold"])

	add_header("Loja")
	for id in GameState.ITEMS.keys():
		var item: Dictionary = GameState.ITEMS[id]
		var row := add_row()
		row_label(row, "%s  (%s)" % [item["name"], UI.fmt_num(item["price"])])
		row_button(row, "Comprar", _on_buy_shop.bind(id))

	add_header("Anúncios de jogadores")
	if GameState.listings.is_empty():
		add_text("Nenhum anúncio no momento.")
	for i in GameState.listings.size():
		var l: Dictionary = GameState.listings[i]
		var item: Dictionary = GameState.ITEMS[l["item"]]
		var row := add_row()
		row_label(row, "%s  (%s)\nVendedor: %s" % [item["name"], UI.fmt_num(l["price"]), l["seller"]], 34)
		if l["seller"] == GameState.current_user:
			row_button(row, "Cancelar", _on_cancel.bind(i))
		else:
			row_button(row, "Comprar", _on_buy_listing.bind(i))


func _on_buy_shop(id: String) -> void:
	report(GameState.buy_item(id), "Comprado!")
	refresh()


func _on_buy_listing(index: int) -> void:
	var l: Dictionary = GameState.listings[index]
	var item: Dictionary = GameState.ITEMS[l["item"]]
	ask("Comprar %s por %s de ouro?" % [item["name"], UI.fmt_num(l["price"])], _do_buy_listing.bind(index))


func _do_buy_listing(index: int) -> void:
	report(GameState.buy_listing(index), "Compra realizada!")
	refresh()


func _on_cancel(index: int) -> void:
	report(GameState.cancel_listing(index), "Anúncio cancelado.")
	refresh()
