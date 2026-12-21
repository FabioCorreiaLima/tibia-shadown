class_name TownSprites
extends RefCounted
## Small drawn pieces every character in town shares: the shadow under the
## feet, the name above the head and the color of each vocation's name.

const VOCATION_COLORS := {
	"knight": Color("#E9C46A"), "paladin": Color("#8EE08A"),
	"sorcerer": Color("#F07A6A"), "druid": Color("#8FD3F0"),
}


static func vocation_color(vocation_id: String) -> Color:
	return VOCATION_COLORS.get(vocation_id, Color.WHITE)


static func shadow(radius: float) -> Polygon2D:
	var polygon := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU * float(i) / 16.0
		points.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.4))
	polygon.polygon = points
	polygon.color = Color(0.08, 0.09, 0.16, 0.35)
	polygon.z_index = -1
	return polygon


static func name_tag(text: String, color: Color, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2(0.5, 0.5)
	label.size = Vector2(240, 24)
	label.position = Vector2(-60, y)
	label.z_index = 20
	return label
