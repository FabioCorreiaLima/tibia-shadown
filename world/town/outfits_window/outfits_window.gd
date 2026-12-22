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
		_list.add_child(_outfit_card(outfit, worn))


## The character in the clothes, whether it is theirs, and the way to get it.
func _outfit_card(outfit: Dictionary, worn: String) -> IconCard:
	var key := str(outfit.get("key", ""))
	var picture := PixelUI.make_portrait(ClassManager.current_class.portrait(), 64.0)
	Outfits.apply(picture.get_child(0) as CanvasItem, ApiClient.outfit_catalog, key)
	var card := IconCard.new(picture, str(outfit.get("title", key)), PixelUI.GOLD if key == worn else PixelUI.LIGHT_TEXT)
	card.add_text(outfit_state_text(outfit, worn), IconCard.GOOD if key == worn else PixelUI.MUTED_TEXT)
	if key == worn:
		return card
	if not ApiClient.owned_outfits.has(key):
		card.add_price("gem", int(outfit.get("priceGems", 0)), ApiClient.gems)
	card.add_action(_outfit_button(outfit))
	return card


func _outfit_button(outfit: Dictionary) -> Button:
	var key := str(outfit.get("key", ""))
	var owned: bool = ApiClient.owned_outfits.has(key)
	var button := PixelUI.make_button("Vestir" if owned else "Comprar", Vector2.ZERO, true)
	button.name = "Outfit_%s" % key
	button.pressed.connect(_on_outfit_pressed.bind(outfit, owned, button))
	return button


func _on_outfit_pressed(outfit: Dictionary, owned: bool, button: Button) -> void:
	var key := str(outfit.get("key", ""))
	var request := ApiClient.wear_outfit if owned else ApiClient.buy_outfit
	_request(button, request.bind(key), func(_data: Dictionary) -> String:
		return "Você está com o %s." % str(outfit.get("title", key)))


static func outfit_state_text(entry: Dictionary, worn: String) -> String:
	var key := str(entry.get("key", ""))
	if key == worn:
		return "Você está usando"
	return "Já é seu" if ApiClient.owned_outfits.has(key) else "À venda"
