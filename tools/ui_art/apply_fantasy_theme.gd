extends SceneTree
## Writes the fantasy look (FantasySkin) into the project themes, so plain Godot
## controls share it.
## godot --headless --path . --script res://tools/ui_art/apply_fantasy_theme.gd

const THEMES := [
	"res://ui/theme/theme.tres",
	"res://ui/theme/mobile_pixel_theme.tres",
]


func _init() -> void:
	for path in THEMES:
		var theme := load(path) as Theme
		_apply_to_theme(theme)
		print("%s -> %s" % [path, error_string(ResourceSaver.save(theme, path))])
	quit()


func _apply_to_theme(theme: Theme) -> void:
	_theme_buttons(theme)
	_theme_panels(theme)
	_theme_texts(theme)
	_theme_checks(theme)
	_theme_bars(theme)
	_theme_scrolls(theme)
	_theme_sliders(theme)


func _theme_buttons(theme: Theme) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		theme.set_stylebox(state, "Button", FantasySkin.button_style("red", state))
	theme.set_stylebox("hover_pressed", "Button", FantasySkin.button_style("red", "pressed"))
	theme.set_stylebox("disabled", "Button", FantasySkin.button_style("disabled"))
	theme.set_color("font_color", "Button", FantasySkin.TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", FantasySkin.GOLD_TEXT)
	theme.set_color("font_hover_pressed_color", "Button", FantasySkin.GOLD_TEXT)
	theme.set_color("font_focus_color", "Button", FantasySkin.TEXT)
	theme.set_color("font_disabled_color", "Button", Color("#C9C4CF"))
	theme.set_color("font_outline_color", "Button", FantasySkin.TEXT_OUTLINE)
	theme.set_constant("outline_size", "Button", 3)


func _theme_panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "PanelContainer", FantasySkin.card_style())
	if theme.has_stylebox("panel", "AlternatePanelContainer") or theme.get_type_variation_base("AlternatePanelContainer") != &"":
		theme.set_stylebox("panel", "AlternatePanelContainer", FantasySkin.card_style(true))
	theme.set_type_variation("OrnatePanelContainer", "PanelContainer")
	theme.set_stylebox("panel", "OrnatePanelContainer", FantasySkin.ornate_panel_style())
	theme.set_stylebox("panel", "Panel", FantasySkin.card_style())
	theme.set_stylebox("panel", "TooltipPanel", FantasySkin.card_style())


func _theme_texts(theme: Theme) -> void:
	theme.set_color("font_color", "Label", FantasySkin.TEXT)
	theme.set_color("font_outline_color", "Label", FantasySkin.TEXT_OUTLINE)
	theme.set_constant("outline_size", "Label", 2)
	theme.set_color("default_color", "RichTextLabel", FantasySkin.TEXT)
	theme.set_color("font_color", "TooltipLabel", FantasySkin.TEXT)

	theme.set_stylebox("normal", "LineEdit", FantasySkin.field_style())
	theme.set_stylebox("focus", "LineEdit", FantasySkin.field_style(true))
	theme.set_stylebox("read_only", "LineEdit", FantasySkin.field_style())
	theme.set_color("font_color", "LineEdit", FantasySkin.TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", FantasySkin.TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", FantasySkin.GOLD_TEXT)
	theme.set_stylebox("normal", "TextEdit", FantasySkin.field_style())
	theme.set_stylebox("focus", "TextEdit", FantasySkin.field_style(true))
	theme.set_color("font_color", "TextEdit", FantasySkin.TEXT)


func _theme_checks(theme: Theme) -> void:
	for check_type in ["CheckBox", "CheckButton"]:
		theme.set_color("font_color", check_type, FantasySkin.TEXT)
		theme.set_color("font_hover_color", check_type, Color.WHITE)
		theme.set_color("font_pressed_color", check_type, FantasySkin.GOLD_TEXT)
		theme.set_color("font_hover_pressed_color", check_type, FantasySkin.GOLD_TEXT)
		theme.set_color("font_focus_color", check_type, FantasySkin.TEXT)
		theme.set_color("font_outline_color", check_type, FantasySkin.TEXT_OUTLINE)
		theme.set_constant("outline_size", check_type, 2)
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			theme.set_stylebox(state, check_type, StyleBoxEmpty.new())


func _theme_bars(theme: Theme) -> void:
	theme.set_stylebox("background", "ProgressBar", FantasySkin.bar_background_style())
	theme.set_stylebox("fill", "ProgressBar", FantasySkin.bar_fill_style(Color("#5FCB4E")))
	theme.set_color("font_color", "ProgressBar", FantasySkin.TEXT)


func _theme_scrolls(theme: Theme) -> void:
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color("#A8843E")
	grabber.border_color = Color("#3A2810")
	grabber.set_border_width_all(1)
	grabber.set_corner_radius_all(3)
	var grabber_hi := grabber.duplicate() as StyleBoxFlat
	grabber_hi.bg_color = Color("#D8B46A")
	var scroll_bg := StyleBoxFlat.new()
	scroll_bg.bg_color = Color(0.05, 0.045, 0.04, 0.8)
	scroll_bg.set_corner_radius_all(3)
	scroll_bg.content_margin_left = 3.0
	scroll_bg.content_margin_right = 3.0
	for bar in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("grabber", bar, grabber)
		theme.set_stylebox("grabber_highlight", bar, grabber_hi)
		theme.set_stylebox("grabber_pressed", bar, grabber_hi)
		theme.set_stylebox("scroll", bar, scroll_bg)


func _theme_sliders(theme: Theme) -> void:
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color("#0E0C0A")
	slider.border_color = FantasySkin.GOLD_LINE
	slider.set_border_width_all(2)
	slider.set_corner_radius_all(3)
	slider.content_margin_top = 4.0
	slider.content_margin_bottom = 4.0
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = Color("#A8843E")
	slider_fill.set_corner_radius_all(3)
	theme.set_stylebox("slider", "HSlider", slider)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
