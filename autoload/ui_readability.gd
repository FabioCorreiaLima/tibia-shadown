extends Node
## Keeps every screen easy to read and to tap, on a phone above all.
##
## Many windows are built in code, each with its own font sizes, and some
## used 11 to 13 px, which on a phone held upright is hard to read.  This
## watches every text control that enters an interface (a CanvasLayer, or a
## screen with no world node above it) and raises its font to at least
## MIN_FONT.  World labels (names over monsters, floating damage
## numbers) are left as they are.

const MIN_FONT := 16
## Controls already checked, so a later size change by the screen is kept.
const DONE_META := &"ui_readability_done"

var raised := 0


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Label or node is Button or node is LineEdit or node is RichTextLabel:
		_check.call_deferred(node)


## `node` has no type: one freed in the same frame could not be passed on.
func _check(node: Variant) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta(DONE_META):
		return
	node.set_meta(DONE_META, true)
	if not is_interface(node):
		return
	var control := node as Control
	if control is RichTextLabel:
		if control.get_theme_font_size("normal_font_size") < MIN_FONT:
			control.add_theme_font_size_override("normal_font_size", MIN_FONT)
			control.add_theme_font_size_override("bold_font_size", MIN_FONT)
			raised += 1
	elif control.get_theme_font_size("font_size") < MIN_FONT:
		control.add_theme_font_size_override("font_size", MIN_FONT)
		raised += 1


## True for a control in an interface, false for one drawn in the game world.
static func is_interface(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null:
		if parent is CanvasLayer:
			return true
		if parent is Node2D:
			return false
		parent = parent.get_parent()
	return true
