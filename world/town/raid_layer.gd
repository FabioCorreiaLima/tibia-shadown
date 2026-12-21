extends Node2D
class_name RaidLayer
## Shows the world invasion in town: one RaidInvader per monster the server
## sent, a banner with how many are left and how long the invasion lasts,
## and the player's weapons switched on while it runs.

var player: Node2D
var training: TrainingGround
var _invaders: Dictionary = {}   # id -> RaidInvader
var _active := false
var _ends_at_ms := 0.0
var _banner: Label


func setup(player_node: Node2D, training_ground: TrainingGround) -> void:
	player = player_node
	training = training_ground
	var layer := CanvasLayer.new()
	layer.name = "RaidBanner"
	layer.layer = 5
	add_child(layer)
	_banner = Label.new()
	_banner.name = "Banner"
	_banner.add_theme_font_size_override("font_size", 22)
	_banner.add_theme_color_override("font_color", Color("#FFD27A"))
	_banner.add_theme_color_override("font_outline_color", Color("#1A0B05"))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -300
	_banner.offset_right = 300
	_banner.offset_top = 96
	_banner.offset_bottom = 130
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	layer.add_child(_banner)


func is_active() -> bool:
	return _active


func invader_count() -> int:
	return _invaders.size()


func invader(id: int) -> RaidInvader:
	return _invaders.get(id)


## Takes the server's view: {active, endsAt, invaders: [{id, pos, hp, max}]}.
func sync(view: Dictionary) -> void:
	var was_active := _active
	_active = bool(view.get("active", false))
	_ends_at_ms = float(view.get("endsAt", 0.0))
	var seen := {}
	if _active:
		for entry in view.get("invaders", []):
			var id := int(entry.get("id", 0))
			if id <= 0:
				continue
			seen[id] = true
			var node: RaidInvader = _invaders.get(id)
			if node == null:
				node = RaidInvader.new()
				node.name = "Invader_%d" % id
				node.invader_id = id
				node.position = entry.get("pos", Vector2.ZERO)
				add_child(node)
				_invaders[id] = node
			node.set_life(float(entry.get("hp", 1.0)), float(entry.get("max", 1.0)))
	for id in _invaders.keys():
		if not seen.has(id):
			_remove(id)
	if was_active != _active:
		_set_weapons()
	_refresh_banner()


func _remove(id: int) -> void:
	var node: RaidInvader = _invaders.get(id)
	_invaders.erase(id)
	if node == null or not is_instance_valid(node):
		return
	node.remove_from_group(Groups.ENEMY)
	node.remove_from_group(&"raid_invader")
	var fade := node.create_tween()
	fade.tween_property(node, "modulate:a", 0.0, 0.35)
	fade.tween_callback(node.queue_free)


## Weapons fire in town while the invasion runs; afterwards only the training
## ground decides.
func _set_weapons() -> void:
	if player == null or not is_instance_valid(player):
		return
	var abilities := player.get_node_or_null("Abilities")
	if abilities == null:
		return
	var training_on := training != null and is_instance_valid(training) and training.is_active()
	abilities.process_mode = Node.PROCESS_MODE_INHERIT if (_active or training_on) else Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	if _active:
		# Leaving the training ground switches weapons off; keep them on.
		var abilities := player.get_node_or_null("Abilities") if player != null and is_instance_valid(player) else null
		if abilities != null and abilities.process_mode != Node.PROCESS_MODE_INHERIT:
			abilities.process_mode = Node.PROCESS_MODE_INHERIT
		_refresh_banner()


func _refresh_banner() -> void:
	if _banner == null:
		return
	_banner.visible = _active
	if not _active:
		return
	var left := int(maxf(0.0, (_ends_at_ms - Time.get_unix_time_from_system() * 1000.0) / 1000.0))
	var monsters := "1 monstro" if _invaders.size() == 1 else "%d monstros" % _invaders.size()
	var text := "Invasão na praça: %s, %d:%02d para acabar" % [monsters, left / 60, left % 60]
	# Called every frame while the raid runs; only touch the label when the text changes.
	if _banner.text != text:
		_banner.text = text
