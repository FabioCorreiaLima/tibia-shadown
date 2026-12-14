extends Control

signal start_singleplayer
signal start_dualplayer
signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const BLUE := Color("#70B9D2")

var _panel: PanelContainer

func _ready() -> void:
	# The scene root has no anchors in the .tscn, so fill the screen here.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.1, 0.1, 0.1, 0.8)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(300, 300), INK)
	_panel = panel
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	panel.add_child(content)

	var title := PixelUI.make_label("Modo de Jogo", 30, INK, true)
	content.add_child(title)

	var vs_single := PixelUI.make_button("Jogar Sozinho", Vector2(0, 50))
	vs_single.pressed.connect(func() -> void: start_singleplayer.emit())
	content.add_child(vs_single)

	var vs_dual := PixelUI.make_button("Jogar em Dupla (Couch Co-op)", Vector2(0, 50))
	vs_dual.pressed.connect(func() -> void: start_dualplayer.emit())
	content.add_child(vs_dual)

	var credits := PixelUI.make_label("Tibia Shadown - Modo Local\nDois jogadores no mesmo teclado", 14, Color("#6F5B5A"), true)
	content.add_child(credits)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 40))
	back_btn.pressed.connect(func() -> void: back_pressed.emit())
	content.add_child(back_btn)

	get_viewport().size_changed.connect(_fit_panel)
	_fit_panel()


func _fit_panel() -> void:
	if _panel == null:
		return
	var vp_size := get_viewport_rect().size
	_panel.custom_minimum_size.x = clampf(vp_size.x - 32.0, 260.0, 420.0)
