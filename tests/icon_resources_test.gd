extends SceneTree
# Checks that every player spell and level-up upgrade
# points to an icon that loads as a 64x64 texture, and that every picture of the
# windows (ArtIcons) exists.
# Run: godot --headless --path . --script res://tests/icon_resources_test.gd

const DIRS := [
	"res://abilities/spells/knight/", "res://abilities/spells/paladin/",
	"res://abilities/spells/sorcerer/", "res://abilities/spells/druid/", "res://abilities/spells/shared/",
	"res://abilities/upgrades/",
]
const EXPECTED := 70  # 66 spells, 4 level-up cards

func _init() -> void:
	var checked := 0
	var problems := 0
	var re := RegEx.create_from_string('\\[ext_resource type="Texture2D" path="([^"]+)" id="icon_tex"\\]')
	for dir in DIRS:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".tres"):
				continue
			var text := FileAccess.get_file_as_string(dir + f)
			checked += 1
			var m := re.search(text)
			if m == null or not text.contains('icon = ExtResource("icon_tex")'):
				problems += 1
				print("NO ICON: ", dir + f)
				continue
			var tex := load(m.get_string(1)) as Texture2D
			if tex == null or tex.get_width() != 64 or tex.get_height() != 64:
				problems += 1
				print("BAD ICON: ", m.get_string(1))
	var pictures: Dictionary = load("res://ui/scripts/art_icons.gd").get_script_constant_map()["_PICTURES"]
	for meaning: String in pictures:
		if not ResourceLoader.exists(pictures[meaning]):
			problems += 1
			print("NO PICTURE: ", pictures[meaning])
	print("checked %d, problems %d" % [checked, problems])
	if problems == 0 and checked == EXPECTED:
		print("ICON_RESOURCES_TEST_PASSED")
		quit(0)
	else:
		print("ICON_RESOURCES_TEST_FAILED")
		quit(1)
