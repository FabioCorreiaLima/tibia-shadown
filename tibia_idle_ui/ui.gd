class_name UI
extends RefCounted
## Helpers de construção de interface. Posições absolutas, base 1080x2400.

const W := 1080.0
const H := 2400.0

const C_SKY := Color("#f8cfc4")
const C_FOREST := Color("#24323c")
const C_FOREST_DARK := Color("#17222a")
const C_SIDE := Color(0.22, 0.17, 0.18, 0.55)
const C_DARK_PANEL := Color(0.1, 0.09, 0.11, 0.80)
const C_SAND := Color("#e8cf93")
const C_FRAME := Color("#7b3e4f")
const C_FRAME_LIGHT := Color("#c98a84")
const C_PEACH := Color("#ffc7a6")
const C_ROW := Color("#d9a08f")
const C_ROW_SEL := Color("#9c5a5e")
const C_RED := Color("#c9645e")
const C_RED_DARK := Color("#6d2f3c")
const C_NAV := Color("#8a5545")
const C_NAV_DARK := Color("#4a2a22")
const C_TEXT := Color("#5b2f40")
const C_WHITE := Color("#ffffff")
const C_GREEN := Color("#3cc23c")
const C_YELLOW := Color("#f5c518")
const C_BLUE := Color("#2b8ef0")
const C_OUTLINE := Color("#3a1a24")


static func box(color: Color, radius := 16, border := 0, border_color := Color.BLACK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	return sb


static func rect(parent: Node, area: Rect2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = area.position
	r.size = area.size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func panel(parent: Node, area: Rect2, color: Color, radius := 16, border := 0,
		border_color := Color.BLACK) -> Panel:
	var p := Panel.new()
	p.position = area.position
	p.size = area.size
	p.add_theme_stylebox_override("panel", box(color, radius, border, border_color))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


static func label(parent: Node, text: String, area: Rect2, font_size := 40, color := C_WHITE,
		align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0, outline_color := C_OUTLINE) -> Label:
	var l := Label.new()
	l.text = text
	l.position = area.position
	l.size = area.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", outline_color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func style_button(b: Button, bg: Color, fg: Color, font_size := 40) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_stylebox_override("normal", box(bg, 10, 8, C_RED_DARK))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.08), 10, 8, C_RED_DARK))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.15), 10, 8, C_RED_DARK))
	b.add_theme_stylebox_override("focus", box(bg, 10, 8, C_RED_DARK))


static func button(parent: Node, text: String, area: Rect2, font_size: int, bg: Color, fg: Color,
		on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = area.position
	b.size = area.size
	style_button(b, bg, fg, font_size)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	juice(b)
	parent.add_child(b)
	return b


## Feedback de toque: o botão encolhe ao apertar e vibra no celular.
static func juice(b: BaseButton) -> void:
	b.pivot_offset = b.size / 2.0
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func(): tween_scale(b, Vector2(0.95, 0.95)))
	b.button_up.connect(func(): tween_scale(b, Vector2.ONE))
	b.pressed.connect(haptic)


static func tween_scale(c: Control, target: Vector2) -> void:
	var t := c.create_tween()
	t.tween_property(c, "scale", target, 0.08)


static func haptic() -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(12)


static func line_edit(parent: Node, area: Rect2, placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.position = area.position
	e.size = area.size
	e.placeholder_text = placeholder
	e.secret = secret
	e.add_theme_font_size_override("font_size", 40)
	e.add_theme_color_override("font_color", C_TEXT)
	e.add_theme_stylebox_override("normal", box(Color("#fff3e8"), 10, 4, C_FRAME))
	parent.add_child(e)
	return e


## Formata valores grandes: 732.7K, 93.9KK.
static func fmt_num(n) -> String:
	var v := int(n)
	if v >= 1000000:
		return "%.1fKK" % (v / 1000000.0)
	if v >= 1000:
		return "%.1fK" % (v / 1000.0)
	return str(v)


## Formata segundos como HH:MM:SS.
static func fmt_time(sec: int) -> String:
	sec = maxi(0, sec)
	return "%02d:%02d:%02d" % [sec / 3600, (sec % 3600) / 60, sec % 60]
