extends Control

const INK := Color("#39252E")
const PAPER := Color("#F7D8AA")
const GOLD := Color("#E9C46A")
const RED := Color("#B85354")
const BLUE := Color("#70B9D2")
const GREEN := Color("#6FAE72")
const LIGHT := Color("#FFF0D7")
const GEM_TEXTURE := preload("res://ui/art/gems/gem.png")

@export_enum(
	"stats", "missions", "market", "npc", "boss", "premium",
	"mail", "rank", "clan", "friends", "event",
	"energy", "gem", "gold", "person", "bag", "battle", "shield", "items",
	"talent", "chat", "skull", "events", "potion", "mana", "antidote",
	"rope", "torch", "lock", "dust", "heart"
) var icon_name := "stats"

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(30, 30)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var icon_size := minf(size.x, size.y)
	if icon_size <= 0.0:
		return
	if icon_name == "gem":
		# The gem currency has its own drawn icon.
		var offset := Vector2((size.x - icon_size) * 0.5, (size.y - icon_size) * 0.5)
		draw_texture_rect(GEM_TEXTURE, Rect2(offset, Vector2(icon_size, icon_size)), false)
		return
	var scale_factor := icon_size / 16.0
	draw_set_transform(
		Vector2((size.x - icon_size) * 0.5, (size.y - icon_size) * 0.5),
		0.0,
		Vector2(scale_factor, scale_factor)
	)
	match icon_name:
		"stats":
			_book()
		"missions":
			_scroll()
		"market":
			_market()
		"npc", "friends":
			_people(icon_name == "friends")
		"boss", "skull":
			_skull()
		"premium":
			_crown()
		"mail":
			_mail()
		"rank":
			_trophy()
		"clan":
			_shield(true)
		"event", "events":
			_calendar()
		"energy":
			_lightning()
		"gem":
			_gem()
		"gold":
			_coin()
		"person":
			_people(false)
		"bag", "items":
			_bag(icon_name == "items")
		"battle":
			_sword()
		"shield":
			_shield(false)
		"talent":
			_talent()
		"chat":
			_chat()
		"potion":
			_flask(RED)
		"mana":
			_flask(BLUE)
		"antidote":
			_flask(GREEN)
		"rope":
			_rope()
		"torch":
			_torch()
		"lock":
			_lock()
		"heart":
			_heart()
		"dust":
			_dust()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _pixel(x: int, y: int, width: int, height: int, color: Color) -> void:
	draw_rect(Rect2(x, y, width, height), color)

func _book() -> void:
	_pixel(2, 1, 12, 14, INK)
	_pixel(4, 3, 4, 10, PAPER)
	_pixel(8, 3, 4, 10, Color("#E6BC83"))
	_pixel(5, 5, 2, 1, INK)
	_pixel(9, 5, 2, 1, INK)
	_pixel(5, 8, 2, 1, INK)
	_pixel(9, 8, 2, 1, INK)

func _scroll() -> void:
	_pixel(4, 1, 9, 14, INK)
	_pixel(5, 3, 7, 10, PAPER)
	_pixel(3, 2, 2, 3, GOLD)
	_pixel(5, 5, 5, 1, RED)
	_pixel(5, 8, 6, 1, BLUE)
	_pixel(5, 11, 4, 1, GREEN)

func _market() -> void:
	_pixel(2, 5, 12, 9, INK)
	_pixel(4, 8, 8, 5, Color("#D8955A"))
	_pixel(1, 3, 14, 3, INK)
	_pixel(2, 2, 12, 2, RED)
	_pixel(4, 2, 2, 4, LIGHT)
	_pixel(8, 2, 2, 4, LIGHT)
	_pixel(12, 2, 2, 4, LIGHT)
	_pixel(6, 9, 4, 4, PAPER)

func _people(two_people: bool) -> void:
	_pixel(2, 5, 5, 6, INK)
	_pixel(3, 2, 4, 4, INK)
	_pixel(4, 3, 2, 2, Color("#D89962"))
	_pixel(2, 7, 5, 3, BLUE)
	_pixel(1, 11, 7, 3, INK)
	_pixel(2, 11, 5, 2, BLUE)
	if two_people:
		_pixel(9, 5, 5, 6, INK)
		_pixel(10, 2, 4, 4, INK)
		_pixel(11, 3, 2, 2, Color("#D89962"))
		_pixel(9, 7, 5, 3, GREEN)
		_pixel(8, 11, 7, 3, INK)
		_pixel(9, 11, 5, 2, GREEN)

func _skull() -> void:
	_pixel(4, 2, 8, 2, INK)
	_pixel(2, 4, 12, 7, INK)
	_pixel(4, 11, 8, 2, INK)
	_pixel(5, 4, 6, 5, Color("#E8DCC8"))
	_pixel(4, 5, 3, 3, RED)
	_pixel(9, 5, 3, 3, RED)
	_pixel(7, 8, 2, 2, INK)
	_pixel(5, 13, 2, 2, INK)
	_pixel(9, 13, 2, 2, INK)

func _crown() -> void:
	_pixel(2, 5, 12, 7, INK)
	_pixel(3, 7, 10, 4, GOLD)
	_pixel(1, 4, 3, 4, GOLD)
	_pixel(6, 2, 4, 4, GOLD)
	_pixel(12, 4, 3, 4, GOLD)
	_pixel(3, 12, 10, 2, INK)

func _mail() -> void:
	_pixel(2, 3, 12, 11, INK)
	_pixel(4, 5, 8, 7, RED)
	_pixel(4, 5, 8, 2, LIGHT)
	_pixel(4, 5, 4, 4, PAPER)
	_pixel(8, 5, 4, 4, Color("#E6BC83"))
	_pixel(5, 10, 6, 1, INK)

func _trophy() -> void:
	_pixel(5, 2, 6, 7, GOLD)
	_pixel(3, 3, 2, 4, INK)
	_pixel(11, 3, 2, 4, INK)
	_pixel(4, 4, 2, 2, GOLD)
	_pixel(10, 4, 2, 2, GOLD)
	_pixel(7, 9, 2, 3, INK)
	_pixel(5, 12, 6, 2, INK)
	_pixel(4, 14, 8, 1, GOLD)

func _shield(guild: bool) -> void:
	_pixel(3, 1, 10, 2, INK)
	_pixel(2, 3, 12, 7, INK)
	_pixel(4, 4, 8, 5, BLUE if not guild else RED)
	_pixel(4, 10, 8, 2, INK)
	_pixel(6, 12, 4, 2, INK)
	_pixel(7, 14, 2, 1, GOLD)
	_pixel(7, 5, 2, 4, GOLD)

func _calendar() -> void:
	_pixel(2, 3, 12, 11, INK)
	_pixel(4, 5, 8, 7, PAPER)
	_pixel(3, 1, 2, 5, RED)
	_pixel(11, 1, 2, 5, RED)
	_pixel(5, 7, 2, 2, BLUE)
	_pixel(9, 7, 2, 2, GREEN)
	_pixel(5, 10, 2, 1, RED)

func _lightning() -> void:
	_pixel(8, 1, 5, 2, GOLD)
	_pixel(6, 3, 5, 3, GOLD)
	_pixel(4, 6, 5, 3, GOLD)
	_pixel(6, 9, 5, 3, GOLD)
	_pixel(5, 12, 4, 3, GOLD)
	_pixel(8, 1, 2, 13, Color("#FFF0A3"))

func _gem() -> void:
	_pixel(5, 2, 6, 2, INK)
	_pixel(3, 4, 10, 3, INK)
	_pixel(4, 7, 8, 3, INK)
	_pixel(6, 10, 4, 3, INK)
	_pixel(7, 13, 2, 1, INK)
	_pixel(5, 4, 6, 2, BLUE)
	_pixel(5, 7, 5, 2, Color("#A5E3E9"))
	_pixel(7, 10, 2, 2, BLUE)

func _coin() -> void:
	var middle := Vector2(8, 8)
	draw_circle(middle, 7.0, Color("#5A3208"))
	draw_circle(middle, 6.0, Color("#F2B632"))
	draw_circle(middle, 4.2, Color("#C98518"))
	draw_circle(middle, 3.4, Color("#FFD766"))
	draw_rect(Rect2(7.2, 5.6, 1.6, 4.8), Color("#A8660F"))

func _bag(items: bool) -> void:
	_pixel(5, 2, 6, 4, INK)
	_pixel(3, 5, 10, 9, INK)
	_pixel(5, 6, 6, 6, Color("#AF704B"))
	_pixel(6, 3, 4, 2, PAPER)
	_pixel(7, 8, 2, 2, GOLD if items else INK)

func _sword() -> void:
	_pixel(10, 1, 3, 3, LIGHT)
	_pixel(8, 4, 3, 3, LIGHT)
	_pixel(6, 7, 3, 3, LIGHT)
	_pixel(4, 10, 3, 3, LIGHT)
	_pixel(3, 12, 3, 3, INK)
	_pixel(8, 10, 2, 2, GOLD)
	_pixel(5, 8, 3, 2, INK)

func _talent() -> void:
	_pixel(4, 2, 8, 2, INK)
	_pixel(5, 4, 6, 4, GOLD)
	_pixel(6, 8, 4, 2, INK)
	_pixel(7, 10, 2, 2, GOLD)

func _chat() -> void:
	_pixel(2, 3, 12, 11, INK)
	_pixel(4, 5, 8, 7, PAPER)
	_pixel(4, 5, 8, 1, LIGHT)
	_pixel(4, 7, 4, 1, BLUE)
	_pixel(8, 7, 4, 1, BLUE)
	_pixel(4, 9, 4, 1, BLUE)
	_pixel(8, 9, 4, 1, BLUE)
	_pixel(3, 11, 2, 1, INK)
	_pixel(11, 11, 2, 1, INK)


func _flask(liquid: Color) -> void:
	_pixel(6, 1, 4, 2, Color("#8B5A2B"))
	_pixel(6, 3, 4, 3, INK)
	_pixel(7, 3, 2, 3, LIGHT)
	_pixel(3, 6, 10, 9, INK)
	_pixel(4, 7, 8, 7, LIGHT)
	_pixel(4, 9, 8, 5, liquid)
	_pixel(5, 10, 2, 2, Color(1, 1, 1, 0.55))

func _rope() -> void:
	_pixel(3, 3, 10, 10, INK)
	_pixel(4, 4, 8, 8, Color("#C9934F"))
	_pixel(6, 6, 4, 4, INK)
	_pixel(5, 5, 2, 1, Color("#E6BC83"))
	_pixel(9, 10, 2, 1, Color("#8B5A2B"))
	_pixel(11, 11, 3, 4, INK)
	_pixel(12, 12, 1, 3, Color("#C9934F"))

func _torch() -> void:
	_pixel(6, 1, 4, 5, INK)
	_pixel(7, 2, 2, 3, GOLD)
	_pixel(7, 1, 2, 1, RED)
	_pixel(6, 6, 4, 2, INK)
	_pixel(7, 6, 2, 1, Color("#7D551A"))
	_pixel(7, 8, 2, 7, INK)
	_pixel(7, 8, 1, 6, Color("#8B5A2B"))


func _lock() -> void:
	draw_rect(Rect2(2, 6, 12, 10), INK)
	draw_rect(Rect2(4, 1, 8, 7), INK)
	draw_rect(Rect2(6, 3, 4, 4), PAPER)
	draw_rect(Rect2(3, 7, 10, 8), GOLD)
	draw_rect(Rect2(7, 9, 2, 4), INK)


func _dust() -> void:
	draw_rect(Rect2(1, 12, 14, 3), INK)
	draw_rect(Rect2(3, 9, 10, 4), INK)
	draw_rect(Rect2(2, 12, 12, 2), Color("#B9A7D9"))
	draw_rect(Rect2(4, 10, 8, 2), Color("#D8CBEF"))
	for spark: Vector2 in [Vector2(3, 5), Vector2(8, 2), Vector2(12, 6), Vector2(7, 6)]:
		draw_rect(Rect2(spark, Vector2(2, 2)), LIGHT)


func _heart() -> void:
	for part: Array in [[INK, 0], [Color("#D8343C"), 1]]:
		var inset: int = part[1]
		_pixel(2 + inset, 2 + inset, 6 - inset, 6 - inset, part[0])
		_pixel(8, 2 + inset, 6 - inset, 6 - inset, part[0])
		for row in 6 - inset:
			_pixel(2 + inset + row, 8 - inset + row, 12 - 2 * (inset + row), 1, part[0])
	_pixel(4, 4, 2, 2, Color("#FF9A94"))
