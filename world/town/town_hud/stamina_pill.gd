class_name StaminaPill
extends VBoxContainer
## How much stamina there is and when the next point comes. It keeps itself up
## to date and hides until the server says the first number.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const COLOR := Color("#F6C65B")
const EMPTY_COLOR := Color("#FF9F7A")

var _points: Label
var _next: Label


func _init() -> void:
	name = "Stamina"
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_points = PixelUI.make_label("", 16, COLOR, false)
	_points.name = "StaminaLabel"
	add_child(PixelUI.make_pill("energy", _points))
	_next = PixelUI.make_label("", 12, PixelUI.MUTED_TEXT, false)
	_next.name = "StaminaNext"
	_next.autowrap_mode = TextServer.AUTOWRAP_OFF
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_next)
	var clock := Timer.new()
	clock.name = "StaminaTimer"
	clock.wait_time = 1.0
	clock.autostart = true
	clock.timeout.connect(refresh)
	add_child(clock)


func _ready() -> void:
	ApiClient.stamina.changed.connect(refresh)
	refresh()


func refresh() -> void:
	visible = not ApiClient.stamina.status.is_empty()
	var points := ApiClient.stamina.points()
	_points.text = "%d/%d" % [points, ApiClient.stamina.most()]
	_points.add_theme_color_override("font_color", COLOR if ApiClient.stamina.has_enough(StaminaApi.STAGE) else EMPTY_COLOR)
	var seconds := ApiClient.stamina.next_in()
	# The line keeps its place, so nothing under it moves when it fills up.
	_next.text = "+1 em %d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else " "
