class_name InventoryScreen
extends OverlayPanel
## Mochila: lista os itens do jogador, com vender e anunciar no mercado.

var gold_label: Label


func _build_content() -> void:
	title_label.text = "Mochila"
	gold_label = UI.label(content, "", Rect2(0, 0, 900, 60), 44, UI.C_TEXT)
	make_list()
	refresh()


func refresh() -> void:
	clear_list()
	var d := GameState.current()
	gold_label.text = "Ouro: %s" % UI.fmt_num(d["gold"])
	var inv: Dictionary = d["inventory"]
	if inv.is_empty():
		add_text("Mochila vazia.")
	for id in inv.keys():
		var item: Dictionary = GameState.ITEMS[id]
		var row := add_row()
		row_label(row, "%s  x%d" % [item["name"], int(inv[id])])
		row_button(row, "Vender", _on_sell.bind(id))
		row_button(row, "Anunciar", _on_list.bind(id))


func _on_sell(id: String) -> void:
	var item: Dictionary = GameState.ITEMS[id]
	var gain := int(item["price"]) / 2
	ask("Vender %s por %s de ouro?" % [item["name"], UI.fmt_num(gain)], _do_sell.bind(id))


func _do_sell(id: String) -> void:
	report(GameState.sell_item(id), "Item vendido.")
	refresh()


func _on_list(id: String) -> void:
	var item: Dictionary = GameState.ITEMS[id]
	var price := int(item["price"]) * 2
	ask("Anunciar %s por %s de ouro?" % [item["name"], UI.fmt_num(price)], _do_list.bind(id, price))


func _do_list(id: String, price: int) -> void:
	report(GameState.list_item(id, price), "Anunciado por %s de ouro." % UI.fmt_num(price))
	refresh()
