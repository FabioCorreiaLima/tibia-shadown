class_name OutfitsWindow
extends TownWindow
## Outfits window: buy looks with gems and wear them.

## The parts of the open window that change.
var _balance: Label
var _list: VBoxContainer
var _result: Label


## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	var modal: Dictionary = _hub.open_modal("Trajes", "Viajante Caio trouxe tecidos de todas as terras do portal", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	_balance = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	_balance.name = "OutfitGems"
	body.add_child(PixelUI.with_icon("gem", _balance))
	body.add_child(PixelUI.make_label("Os trajes só mudam a cor da roupa, na cidade e nas fases. Todos os jogadores online veem.", 13, PixelUI.MUTED_TEXT, true))
	_list = _add_list(body, "OutfitList")
	_result = PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	_result.name = "OutfitResult"
	body.add_child(_result)
	_refresh()
	await ApiClient.refresh_outfits()
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(_list):
		return
	_balance.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)
	_clear(_list)
	if ApiClient.outfit_catalog.is_empty():
		_list.add_child(PixelUI.make_label("Entre com sua conta para ver os trajes.", 14, PixelUI.MUTED_TEXT, true))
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
	button.disabled = true
	var key := str(outfit.get("key", ""))
	var answer: Dictionary = await ApiClient.wear_outfit(key) if owned else await ApiClient.buy_outfit(key)
	if not is_instance_valid(_result):
		return
	_result.text = ("Você está com o %s." % str(outfit.get("title", key))) if answer.ok else outfit_error_text(str(answer.get("code", "")))
	_refresh()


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
