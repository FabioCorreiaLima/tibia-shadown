extends SceneTree
## Small text in an interface is raised to the readable minimum; text in the
## game world (names over monsters, damage numbers) is left alone.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fails := 0
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var small := Label.new()
	small.text = "texto"
	small.add_theme_font_size_override("font_size", 11)
	layer.add_child(small)
	var big := Button.new()
	big.add_theme_font_size_override("font_size", 24)
	layer.add_child(big)
	var world := Node2D.new()
	root.add_child(world)
	var name_tag := Label.new()
	name_tag.add_theme_font_size_override("font_size", 10)
	world.add_child(name_tag)
	await process_frame
	await process_frame
	var minimum: int = root.get_node("UiReadability").MIN_FONT
	if small.get_theme_font_size("font_size") != minimum:
		push_error("small label: %d" % small.get_theme_font_size("font_size")); fails += 1
	if big.get_theme_font_size("font_size") != 24:
		push_error("big button changed: %d" % big.get_theme_font_size("font_size")); fails += 1
	if name_tag.get_theme_font_size("font_size") != 10:
		push_error("world label changed: %d" % name_tag.get_theme_font_size("font_size")); fails += 1
	print("FAILED %d" % fails if fails > 0 else "UI_READABILITY_TEST_PASSED")
	quit(1 if fails > 0 else 0)
