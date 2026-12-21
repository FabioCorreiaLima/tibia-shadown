extends CanvasLayer
## Shown in the middle of the screen when the player falls in a stage. A
## countdown runs while the game is paused; the player can pay gems to get
## back up once per stage or give up, and when the count ends the stage is
## lost. The server takes the gems; this window only asks and shows the answer.

signal revived
signal gave_up

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SECONDS := 7.0
const GEM_TEXTURE := preload("res://ui/art/gems/gem.png")

## Pays for the revive; returns {ok, error}. Set by the stage. Without it,
## the revive goes through at once (used by tests).
var pay_revive: Callable
## Gems the character has (-1 when unknown) and what a revive costs.
var gems := -1
var cost := 15

var _left := SECONDS
var _count: Label
var _done := false
var _waiting := false
var _revive_button: Button
var _message: Label
var _balance: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var content := _build_panel()
	content.add_child(PixelUI.make_label("Reviver", 24, PixelUI.GOLD, true))
	content.add_child(_build_countdown())
	content.add_child(PixelUI.make_label("Escolha uma opção para reviver!", 14, PixelUI.INK, true))
	content.add_child(_build_buttons())
	content.add_child(_build_wallet())
	content.add_child(_build_message())
	content.add_child(PixelUI.make_label("Você pode reviver uma vez por fase.", 12, PixelUI.MUTED_TEXT, true))
	_refresh_wallet()


## The dark screen with the panel in the middle; returns the panel's column.
func _build_panel() -> VBoxContainer:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.45)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PixelUI.make_panel(PixelUI.PEACH, Vector2(320, 0), PixelUI.GOLD_LINE)
	panel.name = "RevivePanel"
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	return content


func _build_countdown() -> Label:
	_count = PixelUI.make_label(str(int(SECONDS)), 56, PixelUI.INK, true)
	_count.name = "Countdown"
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_count.add_theme_constant_override("outline_size", 8)
	return _count


func _build_buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_revive_button = PixelUI.make_button("Reviver  %d" % cost, Vector2(140, 44), true)
	_revive_button.name = "ReviveButton"
	_revive_button.icon = GEM_TEXTURE
	_revive_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_revive_button.expand_icon = false
	_revive_button.add_theme_constant_override("icon_max_width", 22)
	_revive_button.pressed.connect(_on_revive)
	row.add_child(_revive_button)
	var quit := PixelUI.make_button("Desistir", Vector2(112, 44))
	quit.name = "GiveUpButton"
	quit.pressed.connect(_on_give_up)
	row.add_child(quit)
	return row


func _build_wallet() -> HBoxContainer:
	var wallet := HBoxContainer.new()
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.add_theme_constant_override("separation", 6)
	var gem_icon := TextureRect.new()
	gem_icon.texture = GEM_TEXTURE
	gem_icon.custom_minimum_size = Vector2(20, 20)
	gem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wallet.add_child(gem_icon)
	_balance = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	_balance.name = "GemBalance"
	_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	wallet.add_child(_balance)
	return wallet


func _build_message() -> Label:
	_message = PixelUI.make_label("", 13, PixelUI.RED, true)
	_message.name = "ReviveMessage"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(280, 0)
	_message.visible = false
	return _message


## Updates the gem count shown, e.g. when the server answers.
func set_gems(value: int) -> void:
	gems = value
	if is_inside_tree():
		_refresh_wallet()


func _refresh_wallet() -> void:
	_revive_button.text = "Reviver  %d" % cost
	if gems < 0:
		_balance.text = "Suas gemas: ..."
		return
	_balance.text = "Suas gemas: %d" % gems
	if gems < cost and not _waiting:
		_revive_button.disabled = true
		_show_message("Você precisa de %d gemas para reviver." % cost)


func _process(delta: float) -> void:
	if _done or _waiting:
		return
	_left -= delta
	_count.text = str(maxi(ceili(_left), 0))
	if _left <= 0.0:
		_on_give_up()


func _on_revive() -> void:
	if _done or _waiting:
		return
	if pay_revive.is_valid():
		_waiting = true
		_revive_button.disabled = true
		_revive_button.text = "Aguarde..."
		var result: Dictionary = await pay_revive.call()
		_waiting = false
		if _done:
			return
		if not bool(result.get("ok", false)):
			_revive_button.disabled = str(result.get("code", "")) in ["NOT_ENOUGH_GEMS", "REVIVE_USED"]
			_refresh_wallet()
			_show_message(str(result.get("error", "Não foi possível reviver agora.")))
			return
	_done = true
	revived.emit()
	queue_free()


func _show_message(text: String) -> void:
	_message.text = text
	_message.visible = not text.is_empty()


func _on_give_up() -> void:
	if _done:
		return
	_done = true
	gave_up.emit()
	queue_free()
