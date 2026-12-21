class_name OutfitsWindow
extends TownWindow
## Outfits window: buy looks with gems and wear them.


## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	var modal: Dictionary = _hub.open_modal("Trajes", "Viajante Caio trouxe tecidos de todas as terras do portal", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "OutfitGems"
	body.add_child(gems_label)
	body.add_child(PixelUI.make_label("Os trajes só mudam a cor da roupa, na cidade e nas fases. Todos os jogadores online veem.", 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "OutfitList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "OutfitResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		if not is_instance_valid(list):
			return
		gems_label.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)
		for child in list.get_children():
			child.queue_free()
		if ApiClient.outfit_catalog.is_empty():
			list.add_child(PixelUI.make_label("Entre com sua conta para ver os trajes.", 14, PixelUI.MUTED_TEXT, true))
			return
		var worn := Outfits.DEFAULT if ApiClient.worn_outfit.is_empty() else ApiClient.worn_outfit
		for entry in ApiClient.outfit_catalog:
			var key := str(entry.get("key", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(28, 28)
			swatch.color = Color.html(str(entry.get("tint", "#ffffff"))) if float(entry.get("strength", 0.0)) > 0.0 else Color(0.55, 0.45, 0.35)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(swatch)
			var label := PixelUI.make_label(outfit_row_text(entry, worn), 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			if key != worn:
				var owned := ApiClient.owned_outfits.has(key)
				var btn := PixelUI.make_button("Vestir" if owned else "Comprar: %d gemas" % int(entry.get("priceGems", 0)), Vector2(190, 42), false)
				btn.name = "Outfit_%s" % key
				btn.pressed.connect(func() -> void:
					btn.disabled = true
					var answer: Dictionary
					if owned:
						answer = await ApiClient.wear_outfit(key)
					else:
						answer = await ApiClient.buy_outfit(key)
					if not is_instance_valid(result_label):
						return
					result_label.text = ("Você está com o %s." % str(entry.get("title", key))) if answer.ok else outfit_error_text(str(answer.get("code", "")))
					_self.call(_self)
				)
				row.add_child(btn)
			list.add_child(row)
	fill.call(fill)
	if ApiClient.has_active_player():
		await ApiClient.refresh_outfits()
		fill.call(fill)


## "Traje rubi: 25 gemas", "Traje rubi: seu", "Traje rubi: você está usando".
static func outfit_row_text(entry: Dictionary, worn: String) -> String:
	var key := str(entry.get("key", ""))
	var title := str(entry.get("title", key))
	if key == worn:
		return "%s: você está usando" % title
	if ApiClient.owned_outfits.has(key):
		return "%s: seu" % title
	return "%s: %d gemas" % [title, int(entry.get("priceGems", 0))]


static func outfit_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para esse traje."
		"OUTFIT_OWNED":
			return "Esse traje já é seu."
		"OUTFIT_NOT_OWNED":
			return "Compre esse traje antes de vestir."
	return "Não deu para trocar de traje agora. Tente de novo em instantes."
