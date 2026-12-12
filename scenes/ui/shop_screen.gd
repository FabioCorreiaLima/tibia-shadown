extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const GREEN := Color("#6FAE72")

var _currency_label: Label = null

var shop_items: Array[Dictionary] = [
	{"id": "potion_small", "title": "Poção Pequena", "desc": "Recupera vida rapidamente.", "price": 30},
	{"id": "potion_medium", "title": "Poção Média", "desc": "Recupera uma boa quantidade de vida.", "price": 70},
	{"id": "xp_boost", "title": "Impulso de XP", "desc": "+25% de experiência na próxima caça.", "price": 150},
]

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(340, 660), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var title := PixelUI.make_label("Mercado", 24, INK, true)
	content.add_child(title)

	var currency_lbl := PixelUI.make_label("Saldo: %d" % _currency(), 16, Color("#6F5B5A"), true)
	_currency_label = currency_lbl
	content.add_child(currency_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for item in shop_items:
		list.add_child(_make_shop_card(item))

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

func _currency() -> int:
	if SaveManager.save_data.has("player") and SaveManager.save_data["player"].has("meta_upgrade_currency"):
		return SaveManager.save_data["player"]["meta_upgrade_currency"]
	return 0

func _refresh_currency() -> void:
	if _currency_label != null:
		_currency_label.text = "Saldo: %d" % _currency()

func _make_shop_card(item: Dictionary) -> Control:
	var card := PixelUI.make_panel(Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var title_lbl := PixelUI.make_label(item["title"], 16, INK, true)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)
	var price_lbl := PixelUI.make_label("%d" % item["price"], 14, GOLD, true)
	row.add_child(price_lbl)
	var desc := PixelUI.make_label(item["desc"], 13, Color("#5A4646"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var btn := PixelUI.make_button("Comprar", Vector2(0, 40))
	btn.pressed.connect(_on_buy.bind(item))
	btn.name = "Buy_%s" % item["id"]
	v.add_child(btn)
	return card

func _on_buy(item: Dictionary) -> void:
	var currency := _currency()
	if currency < item["price"]:
		var toast := PixelUI.make_label("Saldo insuficiente!", 16, Color.WHITE, true)
		toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		toast.add_theme_constant_override("outline_size", 2)
		toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		toast.offset_top = -120
		add_child(toast)
		var tween := create_tween()
		tween.tween_property(toast, "modulate:a", 0.0, 1.0).set_delay(1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: toast.queue_free())
		return
	SaveManager.save_data["player"]["meta_upgrade_currency"] = currency - item["price"]
	SaveManager.save()
	_refresh_currency()
	var toast := PixelUI.make_label("Compra realizada: %s" % item["title"], 16, GREEN, true)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	toast.add_theme_constant_override("outline_size", 2)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_top = -120
	add_child(toast)
	var tween := create_tween()
	tween.tween_property(toast, "modulate:a", 0.0, 1.0).set_delay(1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: toast.queue_free())

func _on_back() -> void:
	back_pressed.emit()
