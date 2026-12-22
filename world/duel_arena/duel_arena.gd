extends Node2D
## A live fight between two players. The server owns it: this scene sends where
## this character walks and what they cast, and shows what comes back.

const PLAYER_SCENE := preload("res://entities/player/scenes/player.tscn")
const TOWN := "res://world/town/hub_world.tscn"
## Steps sent per second; more than in town, since here they decide who is hit.
const SEND_RATE := 20.0

var player: Player
var opponent: RemoteCharacter
var hud := DuelArenaHud.new()
var _arena: Dictionary = {}
var _own := 1
var _map := DuelArenaMap.new()
var _effects := Node2D.new()
var _camera := Camera2D.new()
var _state: Dictionary = {}
var _send_in := 0.0
var _fighting := false
var _ended := false


func _ready() -> void:
	_arena = NetworkManager.arena
	# It was over before the scene opened: the connection fell or the other one left.
	if _arena.is_empty():
		_go_to_town.call_deferred()
		return
	_own = int(_arena["you"])
	y_sort_enabled = true
	_map.name = "Map"
	add_child(_map)
	_map.setup(_arena["map"])
	_add_fighters()
	_add_layers()
	_add_camera()
	_connect_network()
	_show_state({"to_start": _arena["countdown"], "left": _arena["seconds"], "fighters": _arena["fighters"]})


func _add_fighters() -> void:
	player = PLAYER_SCENE.instantiate()
	player.town_mode = true
	player.position = _fighter(_own)["pos"]
	var abilities := player.get_node_or_null("Abilities")
	if abilities != null:
		abilities.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	# Everybody walks at the server's speed here, and nobody dashes.
	player.movement.stats = null
	player.movement.base_speed = float(_arena["walk_speed"])
	player.input.dash_requested.disconnect(player.movement.start_dash)
	player.mobile_controls.set_dash_button_visible(false)
	player.input.enabled = false
	player.add_child(ArenaRing.new(true))
	opponent = RemoteCharacter.new(_fighter(3 - _own))
	opponent.name = "Opponent"
	opponent.add_child(ArenaRing.new(false))
	add_child(opponent)


func _add_layers() -> void:
	_effects.name = "Effects"
	add_child(_effects)
	var foreground := Node2D.new()
	foreground.name = "Foreground"
	foreground.z_index = 30
	foreground.add_to_group(Groups.FOREGROUND_LAYER)
	add_child(foreground)
	hud.name = "DuelArenaHud"
	add_child(hud)
	hud.setup(_arena)
	hud.spell_wanted.connect(_on_spell_wanted)
	hud.gave_up.connect(NetworkManager.leave_arena)
	hud.left.connect(_go_to_town)


## The whole arena stays on the screen, between the lives and the thumbs.
func _add_camera() -> void:
	_camera.name = "ArenaCamera"
	add_child(_camera)
	_camera.make_current()
	get_viewport().size_changed.connect(_frame_arena)
	_frame_arena()


func _frame_arena() -> void:
	var view := get_viewport_rect().size
	var bottom := DuelArenaHud.BOTTOM if view.y > view.x else 0.0
	var free := Vector2(view.x, view.y - DuelArenaHud.TOP - bottom)
	var zoom := minf(free.x / _map.size.x, free.y / _map.size.y)
	_camera.zoom = Vector2(zoom, zoom)
	_camera.position = _map.size / 2.0 + Vector2(0, (bottom - DuelArenaHud.TOP) / 2.0 / zoom)


func _connect_network() -> void:
	NetworkManager.arena_state_changed.connect(_show_state)
	NetworkManager.arena_cast_seen.connect(_on_cast)
	NetworkManager.arena_life_changed.connect(_on_life_changed)
	NetworkManager.arena_ended.connect(_on_ended)
	NetworkManager.position_corrected.connect(_on_corrected)


func _fighter(side: int) -> Dictionary:
	return _arena["fighters"][side - 1]


func _figure(side: int) -> Node2D:
	if side == _own:
		return player
	return opponent


# ---------------------------------------------------------------- this player
func _process(delta: float) -> void:
	if _state.is_empty():
		return
	var other: Dictionary = _state["fighters"][2 - _own]
	opponent.follow(other["pos"], other["anim"], delta)
	_send_in -= delta
	if _fighting and _send_in <= 0.0:
		_send_in = 1.0 / SEND_RATE
		_send_place()


func _send_place() -> void:
	NetworkManager.send_state(player.global_position, str(player.player_texture.animation))


## The place goes first, so the server casts from where this player sees themselves.
func _on_spell_wanted(key: String) -> void:
	if not _fighting:
		return
	_send_place()
	NetworkManager.send_arena_cast(key)


func _on_corrected(pos: Vector2) -> void:
	if not _ended:
		player.global_position = pos


# ---------------------------------------------------------------- the server
func _show_state(state: Dictionary) -> void:
	if _ended:
		return
	_state = state
	state["total"] = _arena["seconds"]
	hud.show_state(state)
	var started := float(state["to_start"]) <= 0.0
	if started and not _fighting:
		_fighting = true
		player.input.enabled = true


func _on_cast(cast: Dictionary) -> void:
	if _ended:
		return
	var side := int(cast["by"])
	var key := str(cast["spell"])
	var vocation := str(_fighter(side)["vocation"])
	var art := ArenaSpells.art(vocation, key)
	var look: Dictionary = art["look"]
	var rule := _rule(side, key)
	var figure := _figure(side)
	if side == _own and hud.buttons.has(key):
		(hud.buttons[key] as ArenaSpellButton).start_recharge()
	CombatSfx.play(self, art["sound"], cast["from"], 0.0 if side == _own else CombatSfx.ENEMY_OFFSET_DB)
	match str(cast["kind"]):
		"strike":
			figure.play_attack(cast["to"])
		"bolt":
			figure.play_attack(cast["to"])
			var bolt := ArenaBolt.new()
			_effects.add_child(bolt)
			bolt.setup(cast, rule, look, _map)
		"burst":
			figure.play_attack(cast["to"])
			SpellVisuals.play(_effects, look, look.get("center", ""), cast["from"] + Vector2(0, -10))
			SpellVisuals.ring(_effects, look, cast["from"], float(rule.get("radius", 90)) * 0.55)
			SpellVisuals.ring(_effects, look, cast["from"], float(rule.get("radius", 90)) * 0.95, 0.03)
		"mark":
			figure.play_attack(cast["to"])
			var mark := ArenaMark.new()
			_effects.add_child(mark)
			mark.setup(cast["to"], rule, look, side == _own)
		"guard":
			SpellVisuals.on_caster(figure, look, float(rule.get("duration", 4000)) / 1000.0)
		"heal":
			SpellVisuals.on_caster(figure, look)


## The numbers of a spell of either side.
func _rule(side: int, key: String) -> Dictionary:
	for spell: Dictionary in _fighter(side)["spells"]:
		if str(spell.get("key", "")) == key:
			return spell
	return {}


## Someone lost life to a spell, or got some back.
func _on_life_changed(change: Dictionary) -> void:
	if _ended:
		return
	var side := int(change["on"])
	var figure := _figure(side)
	var chest := figure.global_position + Vector2(0, -12)
	if change["heal"]:
		if change["amount"] > 0:
			FloatingText.show_text(get_tree(), chest, "+%d" % change["amount"], Color("#8EE08A"))
		return
	var key := str(change["spell"])
	var art := ArenaSpells.art(str(_fighter(3 - side)["vocation"]), key)
	for bolt in _effects.get_children():
		if bolt is ArenaBolt and bolt.side != side and bolt.spell == key:
			bolt.queue_free()
			break
	SpellVisuals.play(_effects, art["look"], art["look"].get("hit", ""), chest)
	CombatSfx.play(self, art["impact"], chest)
	FloatingText.show_text(get_tree(), chest, "%d%s" % [change["amount"], "!" if change["crit"] else ""],
		Color("#FFD766") if change["crit"] else Color.WHITE)
	if side == _own:
		player.animation.play_hurt()


func _on_ended(end: Dictionary) -> void:
	if _ended:
		return
	_ended = true
	_fighting = false
	player.input.enabled = false
	hud.show_result(end, _own)


func _go_to_town() -> void:
	ScreenTransition.transition_to_scene(TOWN)
