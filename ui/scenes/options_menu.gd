extends CanvasLayer
## The options: volumes, full screen and the way to send feedback. A GM also
## finds the bans here.
## GameSettings applies and keeps what is chosen.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")

## Rain and other stage sounds; made from the effects row so it looks the same.
var ambient_slider: HSlider

@onready var window_button: Button = %WindowButton
@onready var sfx_slider: HSlider = %SfxSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var back_button: Button = %BackButton


func _ready() -> void:
	_add_button("Enviar feedback", "FeedbackButton", FeedbackWindow.open.bind(self))
	if ApiClient.is_gm():
		_add_button("Banimentos (GM)", "BansButton", BansWindow.open.bind(self))
	LegacyMenuLayout.install(self, $MarginContainer/PanelContainer, true, 280.0, 400.0)
	back_button.pressed.connect(_close)
	window_button.pressed.connect(_toggle_fullscreen)
	_bind_slider(sfx_slider, &"SFX")
	_bind_slider(music_slider, &"MUSIC")
	_add_ambient_row()
	_refresh_window_button()
	sfx_slider.grab_focus.call_deferred(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	GameSettings.save()
	back_pressed.emit()


func _bind_slider(slider: HSlider, bus: StringName) -> void:
	slider.custom_minimum_size.y = 40.0
	FantasySkin.apply_slider(slider)
	slider.value = GameSettings.volume(bus)
	slider.value_changed.connect(func(value: float) -> void: GameSettings.set_volume(bus, value))


func _toggle_fullscreen() -> void:
	GameSettings.set_fullscreen(not GameSettings.is_fullscreen())
	_refresh_window_button()


func _refresh_window_button() -> void:
	window_button.text = "Tela cheia" if GameSettings.is_fullscreen() else "Janela"


## Above the button that goes back.
func _add_button(text: String, button_name: String, on_press: Callable) -> void:
	var button := PixelUI.make_button(text, Vector2(0, 42))
	button.name = button_name
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(on_press)
	back_button.add_sibling(button)
	back_button.get_parent().move_child(button, back_button.get_index())


func _add_ambient_row() -> void:
	if not GameSettings.has_bus(&"AMBIENT"):
		return
	var sfx_row := sfx_slider.get_parent()
	# Without its signals: the copied slider would change the effects as well.
	var row := sfx_row.duplicate(DUPLICATE_GROUPS | DUPLICATE_SCRIPTS | DUPLICATE_USE_INSTANTIATION) as Control
	row.name = "AmbientOptionContainer"
	sfx_row.add_sibling(row)
	for child in row.get_children():
		if child is Label:
			(child as Label).text = "Volume do ambiente (chuva)"
		elif child is HSlider:
			ambient_slider = child as HSlider
			ambient_slider.name = "AmbientSlider"
			ambient_slider.unique_name_in_owner = false
			_bind_slider(ambient_slider, &"AMBIENT")
