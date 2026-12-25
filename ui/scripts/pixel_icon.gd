class_name PixelIcon
extends Control
## A small icon drawn pixel by pixel, for the numbers of the game.

const SIDE := 16.0
const INK := Color("#39252E")
const PAPER := Color("#F7D8AA")
const GOLD := Color("#E9C46A")
const RED := Color("#B85354")
const BLUE := Color("#70B9D2")
const LIGHT := Color("#FFF0D7")
const BLOOD := Color("#D8343C")
const GEM_TEXTURE := preload("res://ui/art/gems/gem.png")
## The coin, from the outside in: [radius, colour].
const COIN_RINGS := [[7.0, Color("#5A3208")], [6.0, Color("#F2B632")], [4.2, Color("#C98518")], [3.4, Color("#FFD766")]]
const COIN_MARK := [Rect2(7.2, 5.6, 1.6, 4.8), Color("#A8660F")]
## The rectangles of each icon in a square of 16 pixels, from back to front.
const ART := {
	"battle": [
		[10, 1, 3, 3, LIGHT], [8, 4, 3, 3, LIGHT], [6, 7, 3, 3, LIGHT], [4, 10, 3, 3, LIGHT],
		[3, 12, 3, 3, INK], [8, 10, 2, 2, GOLD], [5, 8, 3, 2, INK],
	],
	"shield": [
		[3, 1, 10, 2, INK], [2, 3, 12, 7, INK], [4, 4, 8, 5, BLUE], [4, 10, 8, 2, INK],
		[6, 12, 4, 2, INK], [7, 14, 2, 1, GOLD], [7, 5, 2, 4, GOLD],
	],
	"energy": [
		[8, 1, 5, 2, GOLD], [6, 3, 5, 3, GOLD], [4, 6, 5, 3, GOLD], [6, 9, 5, 3, GOLD],
		[5, 12, 4, 3, GOLD], [8, 1, 2, 13, Color("#FFF0A3")],
	],
	"skull": [
		[4, 2, 8, 2, INK], [2, 4, 12, 7, INK], [4, 11, 8, 2, INK], [5, 4, 6, 5, Color("#E8DCC8")],
		[4, 5, 3, 3, RED], [9, 5, 3, 3, RED], [7, 8, 2, 2, INK], [5, 13, 2, 2, INK], [9, 13, 2, 2, INK],
	],
	"lock": [
		[2, 6, 12, 10, INK], [4, 1, 8, 7, INK], [6, 3, 4, 4, PAPER], [3, 7, 10, 8, GOLD], [7, 9, 2, 4, INK],
	],
	"dust": [
		[1, 12, 14, 3, INK], [3, 9, 10, 4, INK], [2, 12, 12, 2, Color("#B9A7D9")], [4, 10, 8, 2, Color("#D8CBEF")],
		[3, 5, 2, 2, LIGHT], [8, 2, 2, 2, LIGHT], [12, 6, 2, 2, LIGHT], [7, 6, 2, 2, LIGHT],
	],
	"heart": [
		[2, 2, 6, 6, INK], [8, 2, 6, 6, INK], [2, 8, 12, 1, INK], [3, 9, 10, 1, INK], [4, 10, 8, 1, INK],
		[5, 11, 6, 1, INK], [6, 12, 4, 1, INK], [7, 13, 2, 1, INK],
		[3, 3, 5, 5, BLOOD], [8, 3, 5, 5, BLOOD], [3, 7, 10, 1, BLOOD], [4, 8, 8, 1, BLOOD], [5, 9, 6, 1, BLOOD],
		[6, 10, 4, 1, BLOOD], [7, 11, 2, 1, BLOOD], [4, 4, 2, 2, Color("#FF9A94")],
	],
}

var _icon: String


## `icon`: "gold", "gem" or one of ART.
func _init(icon: String, icon_size: Vector2) -> void:
	_icon = icon
	custom_minimum_size = icon_size
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var side := minf(size.x, size.y)
	draw_set_transform((size - Vector2.ONE * side) * 0.5, 0.0, Vector2.ONE * side / SIDE)
	match _icon:
		"gem":
			draw_texture_rect(GEM_TEXTURE, Rect2(0, 0, SIDE, SIDE), false)
		"gold":
			for ring: Array in COIN_RINGS:
				draw_circle(Vector2.ONE * SIDE * 0.5, ring[0], ring[1])
			draw_rect(COIN_MARK[0], COIN_MARK[1])
		_:
			for part: Array in ART[_icon]:
				draw_rect(Rect2(part[0], part[1], part[2], part[3]), part[4])
