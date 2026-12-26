class_name GemShopWindow
extends ServiceWindow
## Gems for real money: the packs and, after choosing one, its Pix with the QR
## code and the code to copy. The gems arrive by themselves once it is paid.

const SECONDS_BETWEEN_CHECKS := 5.0
const QR_SIDE := 240.0
## The white around the code that a camera needs to find it.
const QR_MARGIN := 14


func open_shop() -> void:
	_open_service("GemShop", "COMPRAR GEMAS", "Pagamento por Pix",
		"As gemas entram sozinhas assim que o Pix é pago. Menores de 18 anos só com a autorização do responsável.", "gem")
	_load(ApiClient.gem_shop.refresh, not ApiClient.gem_shop.packs.is_empty())
	_watch(_list)


func _fill_list() -> void:
	var shop := ApiClient.gem_shop
	if shop.packs.is_empty():
		return
	if not shop.is_open:
		_list.add_child(PixelUI.make_label("A venda de gemas ainda não abriu. Volte em breve!", 15, PixelUI.LIGHT_TEXT, true))
	elif not shop.order.is_empty():
		_show_pix(shop.order)
	else:
		for pack: Dictionary in shop.packs:
			_list.add_child(_pack_card(pack))


func _pack_card(pack: Dictionary) -> IconCard:
	var card := IconCard.for_art("gem", str(pack["title"]))
	card.name = "GemPack_%s" % pack["key"]
	card.add_text(GemShopApi.price_text(int(pack["cents"])), PixelUI.LIGHT_TEXT, 17)
	var button := PixelUI.make_button("Pagar com Pix", Vector2.ZERO, true)
	button.name = "GemBuy_%s" % pack["key"]
	button.pressed.connect(func() -> void:
		_request(button, ApiClient.gem_shop.buy.bind(str(pack["key"])), func(_data: Dictionary) -> String:
			return "Pague no aplicativo do seu banco e volte aqui."))
	card.add_action(button)
	return card


func _show_pix(order: Dictionary) -> void:
	_list.add_child(PixelUI.make_label("%d gemas por %s" % [int(order["gems"]), GemShopApi.price_text(int(order["cents"]))], 18, PixelUI.GOLD, true))
	var picture := _qr_picture(str(order["qrCode"]))
	if picture:
		_list.add_child(picture)
	var copy := PixelUI.make_button("Copiar código Pix", Vector2(0, 46), true)
	copy.name = "PixCopy"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(str(order["code"]))
		_say("Código copiado. No banco, escolha Pix copia e cola."))
	_list.add_child(copy)
	var clock := PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	clock.name = "PixClock"
	_list.add_child(clock)
	_show_time()


## The QR code comes from the server as a PNG in base64.
static func _qr_picture(base64: String) -> PanelContainer:
	var image := Image.new()
	var png := Marshalls.base64_to_raw(base64)
	if png.is_empty() or image.load_png_from_buffer(png) != OK:
		return null
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(image)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(QR_SIDE, QR_SIDE)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color.WHITE
	paper.set_content_margin_all(QR_MARGIN)
	var panel := PanelContainer.new()
	panel.name = "PixQr"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", paper)
	panel.add_child(picture)
	return panel


func _show_time() -> void:
	var clock := _list.find_child("PixClock", true, false) as Label
	if clock:
		var seconds := ApiClient.gem_shop.seconds_left()
		clock.text = "Esperando o pagamento. O código vale por mais %d:%02d." % [seconds / 60, seconds % 60]


## While this window is open, asks from time to time if the Pix was paid.
func _watch(list: VBoxContainer) -> void:
	var next_check := SECONDS_BETWEEN_CHECKS
	while true:
		await _hub.get_tree().create_timer(1.0).timeout
		if list != _list or not is_instance_valid(list):
			return
		if ApiClient.gem_shop.order.is_empty() or _busy:
			continue
		_show_time()
		next_check -= 1.0
		if next_check > 0.0:
			continue
		next_check = SECONDS_BETWEEN_CHECKS
		var answer: Dictionary = await ApiClient.gem_shop.check()
		if list == _list and is_instance_valid(list) and answer.ok:
			show_order(answer.data["order"])


## Says how the order ended; public so tests can feed it.
func show_order(order: Dictionary) -> void:
	match str(order["status"]):
		"pending": return
		"paid": _say("Pagamento recebido: +%d gemas. Obrigado!" % int(order["gems"]))
		_: _say("O código Pix venceu sem pagamento. Escolha de novo.")
	_refresh()
