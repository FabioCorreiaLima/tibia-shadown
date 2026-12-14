extends Node

const SCENES := [
	"res://scenes/ui/LoginScreen.tscn",
	"res://scenes/ui/CharacterSelectScreen.tscn",
	"res://scenes/ui/MainHubScreen.tscn",
	"res://scenes/ui/profile_screen.tscn",
	"res://scenes/ui/missions_screen.tscn",
	"res://scenes/ui/shop_screen.tscn",
	"res://scenes/world/hub_world.tscn",
	"res://scenes/ui/inventory_screen.tscn",
	"res://scenes/ui/bestiary_screen.tscn",
	"res://scenes/ui/talent_screen.tscn",
	"res://scenes/ui/chat_panel.tscn",
	"res://scenes/ui/dual_screen.tscn",
	"res://scenes/ui/game_hud.tscn",
]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var sizes := [
		Vector2i(432, 960),
		Vector2i(360, 640),
		Vector2i(960, 432),
		Vector2i(1280, 720),
	]
	for s in SCENES:
		var packed := load(s) as PackedScene
		if packed == null:
			push_error("Failed to load scene: " + s)
			get_tree().quit(1)
			return
		var inst := packed.instantiate()
		if inst == null:
			push_error("Failed to instantiate scene: " + s)
			get_tree().quit(1)
			return
		add_child(inst)
		for sz in sizes:
			get_window().size = sz
			await get_tree().process_frame
		inst.queue_free()
		await get_tree().process_frame
		print("UI_SCENE_OK:", s)

	print("ALL_UI_SCENES_PASSED")
	get_tree().quit(0)
