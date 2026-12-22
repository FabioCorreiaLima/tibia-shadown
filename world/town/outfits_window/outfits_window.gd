class_name OutfitsWindow
extends ServiceWindow
## Outfits window: buy looks with gems and wear them.


## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	_open_service("Outfit", "Trajes", "Viajante Caio trouxe tecidos de todas as terras do portal",
		"Os trajes só mudam a cor da roupa, na cidade e nas fases. Todos os jogadores online veem.", "gem")
	if ApiClient.outfit_catalog.is_empty():
		_show_only(_list, LOADING_TEXT)
	await ApiClient.refresh_outfits()
	_refresh()


func _fill_list() -> void:
	if ApiClient.outfit_catalog.is_empty():
		_show_only(_list, "Não deu para ler os trajes. Feche e abra de novo.")
		return
	var worn := Outfits.DEFAULT if ApiClient.worn_outfit.is_empty() else ApiClient.worn_outfit
	for outfit in ApiClient.outfit_catalog:
		_list.add_child(_outfit_row(outfit, worn))


func _outfit_row(outfit: Dictionary, worn: String) -> HBoxContainer:
	var button := _outfit_button(outfit) if str(outfit.get("key", "")) != worn else null
	var row := _make_row(outfit_row_text(outfit, worn), 14, button)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(28, 28)
	swatch.color = Color.html(str(outfit.get("tint", "#ffffff"))) if float(outfit.get("strength", 0.0)) > 0.0 else Color(0.55, 0.45, 0.35)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	row.move_child(swatch, 0)
	return row


func _outfit_button(outfit: Dictionary) -> Button:
	var key := str(outfit.get("key", ""))
	var owned: bool = ApiClient.owned_outfits.has(key)
	var button := PixelUI.make_button("Vestir" if owned else "Comprar: %d gemas" % int(outfit.get("priceGems", 0)), Vector2(190, 42), false)
	button.name = "Outfit_%s" % key
	if not owned:
		PixelUI.add_price_icon(button, "gem")
	button.pressed.connect(_on_outfit_pressed.bind(outfit, owned, button))
	return button


func _on_outfit_pressed(outfit: Dictionary, owned: bool, button: Button) -> void:
	var key := str(outfit.get("key", ""))
	var request := ApiClient.wear_outfit if owned else ApiClient.buy_outfit
	_request(button, request.bind(key), func(_data: Dictionary) -> String:
		return "Você está com o %s." % str(outfit.get("title", key)))


## "Traje rubi: 25 gemas", "Traje rubi: seu", "Traje rubi: você está usando".
static func outfit_row_text(entry: Dictionary, worn: String) -> String:
	var key := str(entry.get("key", ""))
	var title := str(entry.get("title", key))
	if key == worn:
		return "%s: você está usando" % title
	if ApiClient.owned_outfits.has(key):
		return "%s: seu" % title
	return "%s: %d gemas" % [title, int(entry.get("priceGems", 0))]
