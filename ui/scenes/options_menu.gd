extends CanvasLayer
## The options: volumes, full screen and the way to send feedback.
## GameSettings applies and keeps what is chosen.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const VOLUMES := [[&"MUSIC", "Música"], [&"SFX", "Efeitos"], [&"AMBIENT", "Ambiente (chuva)"]]

var _fullscreen_button: Button


func _ready() -> void:
	var body: VBoxContainer = ModalShell.build(self, "Opções", _close, Vector2(460, 580))["body"]
	var scroll := TouchScroll.new(12)
	body.add_child(scroll)
	var sound := _add_card(scroll.content, "Som")
	for entry: Array in VOLUMES:
		if GameSettings.has_bus(entry[0]):
			_add_volume(sound, entry[0], entry[1])
	# In the phone's app the game already takes the whole screen.
	if not OS.has_feature("mobile"):
		_add_fullscreen(_add_card(scroll.content, "Tela"))
	var feedback := PixelUI.make_button("Enviar feedback", Vector2(0, 46), true)
	feedback.name = "FeedbackButton"
	feedback.pressed.connect(FeedbackWindow.open.bind(self))
	body.add_child(feedback)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	GameSettings.save()
	back_pressed.emit()


## A titled box; returns the column to fill.
func _add_card(parent: Container, title: String) -> VBoxContainer:
	var card := PixelUI.make_panel(PixelUI.PEACH_CARD)
	parent.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	card.add_child(column)
	var heading := PixelUI.make_label(title, 18, PixelUI.GOLD, false)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(heading)
	return column


## The name and the percentage over the slider.
func _add_volume(column: VBoxContainer, bus: StringName, title: String) -> void:
	var share := PixelUI.make_label("", 15, PixelUI.MUTED_TEXT, false)
	share.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(_row(title, share))
	var slider := HSlider.new()
	slider.name = "%sSlider" % String(bus).to_pascal_case()
	slider.max_value = 1.0
	slider.step = 0.01
	slider.custom_minimum_size.y = 32.0
	FantasySkin.apply_slider(slider)
	var show_share := func(value: float) -> void: share.text = "%d%%" % roundi(value * 100.0)
	slider.value = GameSettings.volume(bus)
	show_share.call(slider.value)
	slider.value_changed.connect(show_share)
	slider.value_changed.connect(func(value: float) -> void: GameSettings.set_volume(bus, value))
	column.add_child(slider)


func _add_fullscreen(column: VBoxContainer) -> void:
	_fullscreen_button = PixelUI.make_button("", Vector2(130, 42))
	_fullscreen_button.name = "FullscreenButton"
	_fullscreen_button.pressed.connect(_toggle_fullscreen)
	column.add_child(_row("Tela cheia", _fullscreen_button))
	_refresh_fullscreen()


func _toggle_fullscreen() -> void:
	GameSettings.set_fullscreen(not GameSettings.is_fullscreen())
	_refresh_fullscreen()


func _refresh_fullscreen() -> void:
	var on := GameSettings.is_fullscreen()
	_fullscreen_button.text = "Ligada" if on else "Desligada"
	FantasySkin.apply_button(_fullscreen_button, "gold" if on else "navy", 15)


## A name on the left and what it is about on the right.
func _row(title: String, value: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := PixelUI.make_label(title, 16, PixelUI.LIGHT_TEXT, false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	value.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(value)
	return row
