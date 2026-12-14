extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var _currency_label: Label = null

var shop_items: Array[Dictionary] = [
	{"id": "potion_small", "title": "Poção Pequena", "desc": "Recupera vida rapidamente.", "price": 30},
	{"id": "potion_medium", "title": "Poção Média", "desc": "Recupera uma boa quantidade de vida.", "price": 70},
	{"id": "xp_boost", "title": "Impulso de XP", "desc": "+25% de experiência na próxima caça.", "price": 150},
]


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Mercado",
		_on_back,
		Vector2(540.0, 720.0),
		"Saldo: %d ouro" % _currency()
	)
	_currency_label = shell["subtitle"]
	var body: VBoxContainer = shell["body"]

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for item in shop_items:
		list.add_child(_make_shop_card(item))


func _currency() -> int:
	return SaveManager.get_meta_upgrade_currency()


func _refresh_currency() -> void:
	if _currency_label != null:
		_currency_label.text = "Saldo: %d ouro" % _currency()


func _make_shop_card(item: Dictionary) -> Control:
	var card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#C48A2C"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	var title_lbl := PixelUI.make_label(str(item["title"]), 16, PixelUI.INK, false)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)

	var price_lbl := PixelUI.make_label("%d ouro" % int(item["price"]), 14, Color("#FFD66B"), false)
	price_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(price_lbl)

	var desc := PixelUI.make_label(str(item["desc"]), 13, PixelUI.MUTED_TEXT, false)
	v.add_child(desc)

	var btn := PixelUI.make_button("Comprar", Vector2(0, 40), true)
	btn.pressed.connect(_on_buy.bind(item))
	btn.name = "Buy_%s" % str(item["id"])
	v.add_child(btn)
	return card


func _on_buy(item: Dictionary) -> void:
	var currency := _currency()
	var price := int(item["price"])
	if currency < price:
		PixelUI.show_toast(self, "Saldo insuficiente!", PixelUI.RED)
		return
	SaveManager.set_meta_upgrade_currency(currency - price)
	_refresh_currency()
	PixelUI.show_toast(self, "Compra realizada: %s" % str(item["title"]), PixelUI.GREEN)


func _on_back() -> void:
	back_pressed.emit()
