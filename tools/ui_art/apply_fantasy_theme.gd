extends SceneTree
## Writes the fantasy look into the project themes.
## godot --headless --path . --script res://tools/ui_art/apply_fantasy_theme.gd

const THEMES := [
	"res://ui/theme/theme.tres",
	"res://ui/theme/mobile_pixel_theme.tres",
]


func _init() -> void:
	var skin: Script = load("res://ui/scripts/fantasy_skin.gd")
	for path in THEMES:
		var theme := load(path) as Theme
		skin.apply_to_theme(theme)
		var err := ResourceSaver.save(theme, path)
		print("%s -> %s" % [path, error_string(err)])
	quit()
