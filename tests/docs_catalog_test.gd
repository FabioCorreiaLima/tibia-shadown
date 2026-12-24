extends SceneTree
## The pages of docs/catalogo say what the game's files say.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/docs_catalog_test.gd
## Prints "DOCS_CATALOG_TEST_PASSED" and exits 0 on success.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Nobody listens on this port, so the items are the ones that ship with the game.
	root.get_node("ApiClient").base_url = "http://127.0.0.1:9"
	await process_frame
	ItemDatabase.use_bundled_file()
	var catalog: GDScript = load("res://tools/docs/catalog_pages.gd")
	var pages: Dictionary = catalog.all()
	var old := pages.keys().filter(func(page: String) -> bool: return FileAccess.get_file_as_string(catalog.FOLDER % page) != pages[page])
	if old.is_empty():
		print("DOCS_CATALOG_TEST_PASSED")
	else:
		printerr("DOCS_CATALOG_TEST_FAILED: run tools/docs/build_catalog.gd, these pages are old: ", ", ".join(old))
	quit(0 if old.is_empty() else 1)
