extends Node2D
class_name RaidLayer
## Shows the world invasion in town: one RaidInvader per monster the server
## sent, a banner with how many are left and how long the invasion lasts, and
## the player's weapons switched on while there is something to fight. When the
## last one falls, the red portal to the boss opens. Nobody dies in town: a
## player who falls sits out for a moment and comes back with full life.

signal player_knocked_out(seconds: float)
## The square is clear and the way to this boss is open.
signal portal_opened(boss_name: String)

const KNOCK_OUT_SECONDS := 5.0

var player: Node2D
var training: TrainingGround
var _invaders: Dictionary = {}   # id -> RaidInvader
var _active := false
## There are monsters in the square.
var _fighting := false
var _portal: RaidPortal
var _ends_at_ms := 0.0
var _banner: Label
var _knocked_out := false


## `banner` is the line of the town's HUD that tells how the invasion goes.
func setup(player_node: Node2D, training_ground: TrainingGround, banner: Label) -> void:
	_banner = banner
	player = player_node
	training = training_ground
	var health := _player_health()
	if health != null:
		health.hold_death = true
		health.downed.connect(_on_player_downed)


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
		bar.visible = _fighting


func is_active() -> bool:
	return _active


func invader_count() -> int:
	return _invaders.size()


func invader(id: int) -> RaidInvader:
	return _invaders.get(id)


## The way to the boss, or null while it is closed.
func portal() -> RaidPortal:
	return _portal


## Takes the server's view: see ServerMessages.raid().
func sync(view: Dictionary) -> void:
	var was_active := _active
	var was_fighting := _fighting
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
	_fighting = not _invaders.is_empty()
	if was_fighting != _fighting:
		_set_weapons()
		_show_player_life()
		if not _fighting and not _knocked_out:
			_restore_player()
	_show_portal(view.get("portal", {}), was_active)
	_refresh_banner()


## Opens or closes the way to the boss. `news` is false for who arrives in
## town with it already open.
func _show_portal(data: Dictionary, news: bool) -> void:
	if not _active or data.is_empty():
		if _portal != null:
			_portal.queue_free()
			_portal = null
		return
	if _portal != null:
		return
	var boss := BossRegistry.find(str(data["boss"]))
	_portal = RaidPortal.new(boss.display_name if boss != null else "Chefe da invasão")
	_portal.position = data["pos"]
	add_child(_portal)
	if news:
		portal_opened.emit(_portal.boss_name)


func _remove(id: int) -> void:
	var node: RaidInvader = _invaders.get(id)
	_invaders.erase(id)
	if node == null or not is_instance_valid(node):
		return
	node.remove_from_group(Groups.ENEMY)
	node.remove_from_group(&"raid_invader")
	node.set_physics_process(false)
	var fade := node.create_tween()
	if _active:
		# Beaten, and not gone because the invasion is over.
		fade.tween_property(node, "rotation", PI * (0.5 if randf() < 0.5 else -0.5), 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		fade.tween_interval(0.4)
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
	abilities.process_mode = Node.PROCESS_MODE_INHERIT if (_fighting or training_on) and not _knocked_out else Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	if _active:
		# Leaving the training ground switches weapons off; keep them on.
		var abilities := player.get_node_or_null("Abilities") if player != null and is_instance_valid(player) else null
		if _fighting and not _knocked_out and abilities != null and abilities.process_mode != Node.PROCESS_MODE_INHERIT:
			abilities.process_mode = Node.PROCESS_MODE_INHERIT
		_refresh_banner()


func _refresh_banner() -> void:
	_banner.visible = _active
	if not _active:
		return
	var left := int(maxf(0.0, (_ends_at_ms - Time.get_unix_time_from_system() * 1000.0) / 1000.0))
	var monsters := "1 monstro" if _invaders.size() == 1 else "%d monstros" % _invaders.size()
	if _portal != null:
		monsters = "%s espera no portal vermelho" % _portal.boss_name
	var text := "Invasão na praça: %s, %d:%02d para acabar" % [monsters, left / 60, left % 60]
	# Called every frame while the raid runs; only touch the label when the text changes.
	if _banner.text != text:
		_banner.text = text
