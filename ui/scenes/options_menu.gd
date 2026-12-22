extends CanvasLayer

const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")

signal back_pressed

@onready var window_button: Button = %WindowButton
@onready var sfx_slider: HSlider = %SfxSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var back_button: Button = %BackButton
## Rain and other stage sounds; made from the effects row so it looks the same.
var ambient_slider: HSlider

func _ready() -> void:
	LegacyMenuLayout.install(self, $MarginContainer/PanelContainer, true, 280.0, 400.0)
	back_button.pressed.connect(on_back_pressed)
	window_button.pressed.connect(on_window_button_pressed)
	sfx_slider.value_changed.connect(on_audio_slider_changed.bind("SFX"))
	music_slider.value_changed.connect(on_audio_slider_changed.bind("MUSIC"))
	_add_ambient_row()
	update_display()

func update_display() -> void:
	window_button.text = "Janela"
	
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		window_button.text = "Tela cheia"
		
	sfx_slider.value = get_bus_volume_percent('SFX')
	music_slider.value = get_bus_volume_percent('MUSIC')
	if ambient_slider != null:
		ambient_slider.value = get_bus_volume_percent('AMBIENT')

func get_bus_volume_percent(bus_name: String) -> float:
	var bus_index := AudioServer.get_bus_index(bus_name)
	var volume_db := AudioServer.get_bus_volume_db(bus_index)
	return db_to_linear(volume_db)

func set_bus_volume_percent(bus_name: String, percent: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	var volume_db := linear_to_db(percent)
	AudioServer.set_bus_volume_db(bus_index, volume_db)

func on_window_button_pressed() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	
	update_display()

func on_audio_slider_changed(value: float, bus_name: String) -> void: 
	set_bus_volume_percent(bus_name, value)

func on_back_pressed() -> void:
	back_pressed.emit()


func _add_ambient_row() -> void:
	if AudioServer.get_bus_index("AMBIENT") < 0:
		return
	var sfx_row := sfx_slider.get_parent()
	var row := sfx_row.duplicate() as Control
	row.name = "AmbientOptionContainer"
	sfx_row.get_parent().add_child(row)
	sfx_row.get_parent().move_child(row, sfx_row.get_index() + 1)
	for child in row.get_children():
		if child is Label:
			(child as Label).text = "Volume do ambiente (chuva)"
		elif child is HSlider:
			ambient_slider = child as HSlider
			ambient_slider.name = "AmbientSlider"
			ambient_slider.unique_name_in_owner = false
	if ambient_slider != null:
		ambient_slider.value_changed.connect(on_audio_slider_changed.bind("AMBIENT"))
