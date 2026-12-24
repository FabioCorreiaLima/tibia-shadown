class_name PagedList
extends TouchScroll
## A long list of cards: it builds one page and leaves the rest for the button
## at the end, so opening hundreds of items stays quick.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const PAGE := 40

var _entries: Array = []
var _build: Callable
var _shown := PAGE


func _init(list_name: String) -> void:
	super(8)
	content.name = list_name


## `build` turns an entry into its card. With `from_start` the list goes back to
## the first page; without it, it stays where the player is.
func fill(entries: Array, build: Callable, empty_text: String, from_start: bool) -> void:
	_entries = entries
	_build = build
	if from_start:
		_shown = PAGE
		scroll_vertical = 0
	PixelUI.clear(content)
	if entries.is_empty():
		content.add_child(PixelUI.make_label(empty_text, 14, PixelUI.MUTED_TEXT, true))
	_add_cards(0)


func _add_cards(from: int) -> void:
	for entry: Variant in _entries.slice(from, _shown):
		content.add_child(_build.call(entry))
	var left := _entries.size() - _shown
	if left <= 0:
		return
	var more := PixelUI.make_button("Mostrar mais %d" % mini(PAGE, left), Vector2(0, 44))
	more.name = "ShowMore"
	more.pressed.connect(_show_more.bind(more))
	content.add_child(more)


func _show_more(button: Button) -> void:
	content.remove_child(button)
	button.queue_free()
	_shown += PAGE
	_add_cards(_shown - PAGE)
