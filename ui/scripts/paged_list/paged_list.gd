class_name PagedList
extends TouchScroll
## A long list of tiles, two to a line: it builds one page and leaves the rest
## for the button at the end, so opening hundreds of items stays quick.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const PAGE := 40
const COLUMNS := 2

## The tiles on screen.
var tiles := GridContainer.new()
var _entries: Array = []
var _build: Callable
var _shown := PAGE
var _more: Button
var _empty: Label


func _init(list_name: String) -> void:
	super(6)
	content.name = list_name
	tiles.columns = COLUMNS
	tiles.add_theme_constant_override("h_separation", 6)
	tiles.add_theme_constant_override("v_separation", 6)
	content.add_child(tiles)
	_empty = PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	_empty.name = "EmptyText"
	content.add_child(_empty)
	_more = PixelUI.make_button("", Vector2(0, 44))
	_more.name = "ShowMore"
	_more.pressed.connect(_show_more)
	content.add_child(_more)


## `build` turns an entry into its tile. With `from_start` the list goes back to
## the first page; without it, it stays where the player is.
func fill(entries: Array, build: Callable, empty_text: String, from_start: bool) -> void:
	_entries = entries
	_build = build
	if from_start:
		_shown = PAGE
		scroll_vertical = 0
	PixelUI.clear(tiles)
	_empty.text = empty_text
	_empty.visible = entries.is_empty()
	_add_tiles(0)


func _add_tiles(from: int) -> void:
	for entry: Variant in _entries.slice(from, _shown):
		tiles.add_child(_build.call(entry))
	# A lone tile keeps its half of the line.
	if _entries.size() == 1:
		var space := Control.new()
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiles.add_child(space)
	var left := _entries.size() - _shown
	_more.visible = left > 0
	_more.text = "Mostrar mais %d" % mini(PAGE, left)


func _show_more() -> void:
	_shown += PAGE
	_add_tiles(_shown - PAGE)
