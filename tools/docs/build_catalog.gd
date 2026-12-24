extends SceneTree
## Writes docs/catalogo from the game's files. Run it after changing items,
## stages, monsters, bosses, spells or talents:
##
##   godot --headless --path . --audio-driver Dummy --script res://tools/docs/build_catalog.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog: GDScript = load("res://tools/docs/catalog_pages.gd")
	ItemDatabase.use_bundled_file()
	var pages: Dictionary = catalog.all()
	for page: String in pages:
		var file := FileAccess.open(catalog.FOLDER % page, FileAccess.WRITE)
		file.store_string(pages[page])
		print("docs/catalogo/%s.md" % page)
	quit()
