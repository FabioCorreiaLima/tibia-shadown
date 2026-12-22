class_name ListAndDetail
extends BoxContainer
## A list with the card of what was picked: one over the other on a phone held
## upright, side by side when the window is wide. The card scrolls when it is
## taller than its room, so its buttons are always within reach.

## From this width on, the card sits beside the list.
const WIDE := 700.0
const DETAIL_WIDTH := 330.0
## Upright, the card takes at most this share of the height.
const MOST_DETAIL_SHARE := 0.6

## Put the card in here.
var detail: Container
var _detail_scroll: TouchScroll


func _init(list: Control) -> void:
	vertical = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	add_child(list)
	_detail_scroll = TouchScroll.new(6)
	detail = _detail_scroll.content
	add_child(_detail_scroll)
	resized.connect(_arrange)
	detail.minimum_size_changed.connect(_arrange)


func _arrange() -> void:
	var wide := size.x >= WIDE
	vertical = not wide
	_detail_scroll.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL if wide else Control.SIZE_SHRINK_END
	_detail_scroll.custom_minimum_size = Vector2(DETAIL_WIDTH, 0.0) if wide \
		else Vector2(0.0, minf(detail.get_combined_minimum_size().y, size.y * MOST_DETAIL_SHARE))
