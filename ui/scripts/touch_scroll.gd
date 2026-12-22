class_name TouchScroll
extends ScrollContainer
## A vertical list that a finger can drag from anywhere, also when the drag
## starts on a card, a field or a button. Put the rows in `content`.
##
## Controls that stop pointer events are set to pass them on; they still get
## the tap first, and the scroll cancels a button's press once the finger moves.

## Always at the newest line, unless the player scrolled up to read.
var follows_end := false
var content: Container

var _was_at_end := true


## `rows` is a VBoxContainer unless another container is given.
func _init(separation: int = 8, rows: Container = null) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Reached by the keyboard as well: the focused control scrolls into view.
	follow_focus = true
	content = rows if rows != null else VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if rows == null:
		content.add_theme_constant_override("separation", separation)
	add_child(content)


func _enter_tree() -> void:
	let_drags_through(content)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _ready() -> void:
	var bar := get_v_scroll_bar()
	bar.value_changed.connect(func(_value: float) -> void: _was_at_end = _is_at_end())
	bar.changed.connect(func() -> void:
		if follows_end and _was_at_end:
			scroll_vertical = ceili(bar.max_value)
	)


static func let_drags_through(node: Node) -> void:
	var control := node as Control
	if control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		let_drags_through(child)


func _on_node_added(node: Node) -> void:
	if node is Control and content.is_ancestor_of(node):
		let_drags_through(node)


func _is_at_end() -> bool:
	var bar := get_v_scroll_bar()
	return bar.value + bar.page >= bar.max_value - 4.0
