extends Node2D
class_name RaidLayer
## Shows the world invasion in town: one RaidInvader per monster the server
## sent, a banner with how many are left and how long the invasion lasts,
## and the player's weapons switched on while it runs. Nobody dies in town: a
## player who falls sits out for a moment and comes back with full life.

signal player_knocked_out(seconds: float)

const KNOCK_OUT_SECONDS := 5.0

var player: Node2D
var training: TrainingGround
var _invaders: Dictionary = {}   # id -> RaidInvader
var _active := false
var _ends_at_ms := 0.0
var _banner: Label
var _knocked_out := false


func setup(player_node: Node2D, training_ground: TrainingGround) -> void:
	player = player_node
	training = training_ground
	var health := _player_health()
	if health != null:
		health.hold_death = true
		health.downed.connect(_on_player_downed)
	var layer := CanvasLayer.new()
	layer.name = "RaidBanner"
	layer.layer = 5
	add_child(layer)
	_banner = Label.new()
	_banner.name = "Banner"
	_banner.add_theme_font_size_override("font_size", 16)
	_banner.add_theme_color_override("font_color", Color("#FFD27A"))
	_banner.add_theme_color_override("font_outline_color", Color("#1A0B05"))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	# Below the town panel and its buttons; wraps on an upright phone.
	_banner.offset_left = 12
	_banner.offset_right = -12
	_banner.offset_top = 124
	_banner.offset_bottom = 168
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	layer.add_child(_banner)


func _player_health() -> HealthComponent:
	if player == null or not is_instance_valid(player):
		return null
	return player.get_node_or_null("HealthComponent") as HealthComponent


func _on_player_downed() -> void:
	_knocked_out = true
	_set_weapons()
	player_knocked_out.emit(KNOCK_OUT_SECONDS)
	await get_tree().create_timer(KNOCK_OUT_SECONDS).timeout
	_knocked_out = false
	_restore_player()
	_set_weapons()


func _restore_player() -> void:
	var health := _player_health()
	if health != null:
		health.revive(health.max_health)


## The life bar over the player shows only while there is something to fight.
func _show_player_life() -> void:
	var bar: CanvasItem = player.get("health_bar") if player != null and is_instance_valid(player) else null
	if bar != null:
		bar.visible = _active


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
				node = _new_invader(str(entry.get("boss", "")))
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
		_show_player_life()
		if not _active and not _knocked_out:
			_restore_player()
	_refresh_banner()


func _new_invader(boss_id: String) -> RaidInvader:
	var data := BossRegistry.find(boss_id)
	if data == null:
		return RaidInvader.new()
	var leader := RaidBoss.new()
	leader.boss_data = data
	return leader


func boss() -> RaidBoss:
	for node in _invaders.values():
		if node is RaidBoss:
			return node
	return null


func _remove(id: int) -> void:
	var node: RaidInvader = _invaders.get(id)
	_invaders.erase(id)
	if node == null or not is_instance_valid(node):
		return
	node.remove_from_group(Groups.ENEMY)
	node.remove_from_group(&"raid_invader")
	node.set_physics_process(false)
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
	abilities.process_mode = Node.PROCESS_MODE_INHERIT if (_active or training_on) and not _knocked_out else Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	if _active:
		# The boss leaves the player alone while they are down.
		var raid_boss := boss()
		if raid_boss != null:
			raid_boss.set_physics_process(not _knocked_out)
		# Leaving the training ground switches weapons off; keep them on.
		var abilities := player.get_node_or_null("Abilities") if player != null and is_instance_valid(player) else null
		if not _knocked_out and abilities != null and abilities.process_mode != Node.PROCESS_MODE_INHERIT:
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
	var raid_boss := boss()
	if raid_boss != null:
		monsters = "derrote %s" % raid_boss.boss_data.display_name
	var text := "Invasão na praça: %s, %d:%02d para acabar" % [monsters, left / 60, left % 60]
	# Called every frame while the raid runs; only touch the label when the text changes.
	if _banner.text != text:
		_banner.text = text
