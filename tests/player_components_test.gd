extends SceneTree
# Phase 3, first PR: the player components. Checks InputComponent,
# MovementComponent, AnimationComponent and AttackComponent one by one, then how
# PlayerBase and the real player scene wire them together.
# Run: godot --headless --path . --audio-driver Dummy --script res://tests/player_components_test.gd

const DASH_EFFECT := "res://abilities/scenes/dash_ability_controller/dash_ability_controller.tscn"
const INPUT_ACTIONS := ["move_left", "move_right", "move_up", "move_down", "dash"]

var problems := 0


## A stand-in for the touch joystick: any node with get_movement_vector().
class StickStub extends Node:
	var value := Vector2.ZERO

	func get_movement_vector() -> Vector2:
		return value


func _initialize() -> void:
	# A runtime error inside the test would leave it hanging; this ends it instead.
	create_timer(60.0).timeout.connect(func() -> void:
		print("PLAYER_COMPONENTS_TEST_FAILED (timeout)")
		quit(2)
	)
	_run()


func _run() -> void:
	await process_frame
	_input_component()
	_movement_component()
	_animation_component()
	_attack_component()
	_player_base()
	await _player_scene()
	await _game_master()
	_release_inputs()
	if problems == 0:
		print("PLAYER_COMPONENTS_TEST_PASSED")
		quit(0)
	else:
		print("PLAYER_COMPONENTS_TEST_FAILED (%d)" % problems)
		quit(1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		problems += 1
		print("FAIL: ", what)


func _near(a: float, b: float, tolerance: float = 0.01) -> bool:
	return absf(a - b) <= tolerance


func _release_inputs() -> void:
	for action in INPUT_ACTIONS:
		Input.action_release(action)


func _action_event(action: String, pressed: bool) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = StringName(action)
	event.pressed = pressed
	return event


# ------------------------------------------------------------ InputComponent
func _input_component() -> void:
	_release_inputs()
	var source := InputComponent.new()
	root.add_child(source)
	var moves: Array[Vector2] = []
	var dashes := [0]
	source.move_requested.connect(func(direction: Vector2) -> void: moves.append(direction))
	source.dash_requested.connect(func() -> void: dashes[0] += 1)

	_check(source.read_movement_vector() == Vector2.ZERO, "input: nothing pressed reads zero")
	source._process(0.016)
	_check(moves.size() == 1 and moves[0] == Vector2.ZERO, "input: a zero direction goes out every frame")

	Input.action_press("move_right")
	Input.action_press("move_down")
	_check(source.read_movement_vector() == Vector2(1.0, 1.0), "input: keys add up on both axes")
	source._process(0.016)
	_check(moves.back().is_equal_approx(Vector2(1.0, 1.0).normalized()), "input: the direction goes out normalized")
	Input.action_press("move_left")
	_check(source.read_movement_vector() == Vector2(0.0, 1.0), "input: opposite keys cancel out")
	_release_inputs()

	var stick := StickStub.new()
	stick.value = Vector2(0.0, -0.5)
	source.mobile_controls = stick
	_check(source.read_movement_vector() == Vector2(0.0, -0.5), "input: the touch stick is read")
	Input.action_press("move_right")
	_check(source.read_movement_vector() == Vector2(1.0, -0.5), "input: touch and keys add up")
	_release_inputs()
	source.mobile_controls = null
	stick.free()

	source.enabled = false
	var sent := moves.size()
	source._process(0.016)
	source._input(_action_event("dash", true))
	_check(moves.size() == sent and dashes[0] == 0, "input: a disabled component sends nothing")
	source.enabled = true

	source._input(_action_event("dash", true))
	_check(dashes[0] == 1, "input: the dash key asks for a dash")
	source._input(_action_event("dash", false))
	source._input(_action_event("move_left", true))
	_check(dashes[0] == 1, "input: releasing the key, or another key, asks for no dash")

	var attacks: Array[Vector2] = []
	source.attack_requested.connect(func(at: Vector2) -> void: attacks.append(at))
	source._input(_action_event("dash", true))
	_check(attacks.is_empty(), "input: there is no attack key by default")
	InputMap.add_action(&"test_attack")
	source.attack_action = &"test_attack"
	source._input(_action_event("test_attack", true))
	_check(attacks.size() == 1, "input: with an attack key set, it asks for an attack")
	InputMap.erase_action(&"test_attack")
	source.free()


# --------------------------------------------------------- MovementComponent
func _movement_component() -> void:
	var body := CharacterBody2D.new()
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var stats := StatsComponent.new()
	var movement := MovementComponent.new()
	body.add_child(stats)
	body.add_child(movement)
	root.add_child(body)
	# The test calls step() itself, so the engine must not step as well.
	movement.set_process(false)
	movement.body = body
	var steps: Array[Vector2] = []
	var dashes: Array[Vector2] = []
	var finished := [0]
	movement.moved.connect(func(now: Vector2) -> void: steps.append(now))
	movement.dashed.connect(func(heading: Vector2) -> void: dashes.append(heading))
	movement.dash_finished.connect(func() -> void: finished[0] += 1)

	_check(movement.max_speed == movement.base_speed, "movement: with no stats, base_speed rules")
	movement.stats = stats
	stats.base_movement_speed = 80.0
	_check(_near(movement.max_speed, 80.0), "movement: the speed comes from the StatsComponent")
	var buff := stats.add_modifier(1.0, 0.0, 1.5, 0.0)
	_check(_near(movement.max_speed, 120.0), "movement: a speed buff counts")
	stats.remove_modifier(buff)
	_check(_near(movement.max_speed, 80.0), "movement: the buff ends")

	movement.set_direction(Vector2(3.0, 4.0))
	_check(_near(movement.direction.length(), 1.0, 0.001), "movement: a long direction is cut to length 1")
	movement.set_direction(Vector2(0.3, 0.0))
	_check(_near(movement.direction.x, 0.3, 0.001), "movement: a short direction (soft stick) is kept")

	movement.set_direction(Vector2.RIGHT)
	movement.step(0.1)
	var expected := 80.0 * (1.0 - exp(-30.0 * 0.1))
	_check(_near(movement.velocity.x, expected, 0.05), "movement: speeds up the way the old VelocityComponent did")
	_check(steps.size() == 1 and steps[0] == movement.velocity, "movement: moved carries the velocity")
	_check(_near(body.velocity.x, movement.velocity.x, 0.001), "movement: the body receives the velocity")
	for _i in 20:
		movement.step(0.1)
	_check(_near(movement.velocity.x, 80.0, 0.5), "movement: reaches the top speed")
	movement.set_direction(Vector2.ZERO)
	for _i in 20:
		movement.step(0.1)
	_check(movement.velocity.length() < 0.5, "movement: slows down to a stop")

	movement.velocity = Vector2.ZERO
	movement.set_direction(Vector2.RIGHT)
	_check(movement.can_dash and not movement.dashing, "movement: ready to dash at the start")
	_check(movement.start_dash(), "movement: the dash starts")
	_check(movement.dashing and not movement.can_dash, "movement: dashing, and not ready for another")
	_check(dashes.size() == 1 and dashes[0] == Vector2.RIGHT, "movement: dashed carries the direction")
	_check(not movement.start_dash() and dashes.size() == 1, "movement: no second dash in the middle of one")
	movement.step(0.15)
	_check(movement.velocity.x > 200.0, "movement: the dash is much faster than walking")
	movement.step(0.15)
	_check(movement.dashing and finished[0] == 0, "movement: still dashing after 0.3 s")
	movement.step(0.15)
	_check(not movement.dashing and finished[0] == 1, "movement: the dash is over after 0.4 s")
	_check(not movement.can_dash, "movement: the cooldown starts when the dash ends")
	movement.step(0.1)
	_check(not movement.can_dash, "movement: 0.1 s into the cooldown, still not ready")
	movement.step(0.15)
	_check(movement.can_dash, "movement: ready to dash again after the cooldown")
	_check(movement.start_dash(), "movement: a second dash can start")

	movement.enabled = false
	var count := steps.size()
	var before := movement.velocity
	movement.step(0.1)
	_check(steps.size() == count and movement.velocity == before, "movement: disabled, it does not move")
	movement.enabled = true
	movement.body = null
	movement.step(0.1)
	_check(steps.size() == count, "movement: with no body there is no step, and no crash")
	body.free()


# ------------------------------------------------------- AnimationComponent
func _animation_component() -> void:
	_check(AnimationComponent.direction_suffix(Vector2(5.0, 1.0)) == "right", "animation: more x than y, to the right")
	_check(AnimationComponent.direction_suffix(Vector2(-3.0, 1.0)) == "left", "animation: more x than y, to the left")
	_check(AnimationComponent.direction_suffix(Vector2(0.1, 2.0)) == "down", "animation: more y than x, down")
	_check(AnimationComponent.direction_suffix(Vector2(0.0, -1.0)) == "up", "animation: up")
	_check(AnimationComponent.direction_suffix(Vector2.ZERO) == "down", "animation: no direction looks down")
	var bare := AnimationComponent.new()
	_check(not bare.has_directional_animations(), "animation: no sprite, no directions")
	bare.free()

	_directional_animation()
	_plain_animation()
	_dash_animation()


func _directional_animation() -> void:
	var names: Array[String] = []
	for side in ["down", "up", "left", "right"]:
		for prefix in ["idle", "walk", "attack", "hitflash"]:
			names.append(prefix + side)
	var rig := _animation_rig(_frames(names), false)
	var body: Node2D = rig["body"]
	var visuals: Node2D = rig["visuals"]
	var sprite: AnimatedSprite2D = rig["sprite"]
	var animation: AnimationComponent = rig["animation"]

	_check(animation.has_directional_animations(), "animation: knows the sprite has directions")
	animation.play_movement(Vector2.ZERO, 75.0)
	_check(_playing(sprite) == "idledown", "animation: stands facing down at the start")
	animation.play_movement(Vector2(60.0, 0.0), 75.0)
	_check(_playing(sprite) == "walkright" and animation.facing == "right", "animation: walks to the right")
	_check(_near(sprite.speed_scale, 0.8, 0.001), "animation: the step speed follows the speed")
	animation.play_movement(Vector2(0.5, 0.0), 75.0)
	_check(_playing(sprite) == "idleright", "animation: stopped, it keeps facing the last way")
	animation.play_movement(Vector2(0.0, -60.0), 75.0)
	_check(_playing(sprite) == "walkup", "animation: walks up")
	_check(visuals.scale == Vector2.ONE, "animation: a sprite with directions is never mirrored")

	body.global_position = Vector2(100.0, 100.0)
	var ended: Array[String] = []
	animation.animation_finished.connect(func(ended_name: StringName) -> void: ended.append(String(ended_name)))
	_check(animation.play_attack(Vector2(100.0, 40.0)), "animation: the attack plays")
	_check(_playing(sprite) == "attackup" and animation.is_busy(), "animation: attacks toward the target, and is busy")
	animation.play_movement(Vector2(60.0, 0.0), 75.0)
	_check(_playing(sprite) == "attackup", "animation: walking does not cut the attack")
	animation.play_hurt()
	_check(_playing(sprite) == "attackup", "animation: a hit does not cut the attack either")
	sprite.animation_finished.emit()
	_check(not animation.is_busy(), "animation: the attack ends with its animation")
	_check(ended.size() == 1 and ended[0] == "attackup", "animation: animation_finished says which one ended")

	animation.play_hurt()
	_check(_playing(sprite) == "hitflashup" and animation.is_busy(), "animation: the hit flash faces the same way")
	_check(visuals.modulate.g < 0.5, "animation: the body flashes red")
	sprite.animation_finished.emit()
	_check(not animation.is_busy(), "animation: the hit flash ends")

	animation.play_movement(Vector2.ZERO, 75.0)
	animation.locked = true
	animation.play_movement(Vector2(-60.0, 0.0), 75.0)
	_check(_playing(sprite) == "idleup", "animation: locked, it keeps its pose")
	animation.locked = false
	body.free()

	var partial := _animation_rig(_frames(["idledown", "attackdown"]), false)
	var partial_animation: AnimationComponent = partial["animation"]
	_check(not partial_animation.play_attack(Vector2(-50.0, 0.0)), "animation: no attack animation, no attack")
	_check(not partial_animation.is_busy(), "animation: and nothing is left stuck")
	var partial_body: Node2D = partial["body"]
	partial_body.free()


func _plain_animation() -> void:
	var rig := _animation_rig(_frames(["idle", "walk", "attack"]), true)
	var body: Node2D = rig["body"]
	var visuals: Node2D = rig["visuals"]
	var sprite: AnimatedSprite2D = rig["sprite"]
	var clips: AnimationPlayer = rig["clips"]
	var animation: AnimationComponent = rig["animation"]

	_check(not animation.has_directional_animations(), "animation: a sprite with only idle and walk has no directions")
	animation.play_movement(Vector2(60.0, 0.0), 75.0)
	_check(_playing(sprite) == "walk" and visuals.scale == Vector2(1.0, 1.0), "animation: walks, facing right")
	_check(clips.current_animation == "walk", "animation: the walk clip moves the body")
	animation.play_movement(Vector2(-60.0, 0.0), 75.0)
	_check(visuals.scale == Vector2(-1.0, 1.0), "animation: with no directions, the body is mirrored to the left")
	animation.play_movement(Vector2.ZERO, 75.0)
	_check(_playing(sprite) == "idle" and visuals.scale == Vector2(-1.0, 1.0), "animation: stopped, it keeps its side")
	_check(clips.current_animation == "idle", "animation: the idle clip plays")
	_check(animation.play_attack(Vector2(50.0, 0.0)), "animation: the plain sprite attacks")
	_check(_playing(sprite) == "attack" and visuals.scale == Vector2(1.0, 1.0), "animation: and turns to the target")
	body.free()


func _dash_animation() -> void:
	var rig := _animation_rig(_frames(["idle", "walk"]), true)
	var body: Node2D = rig["body"]
	var clips: AnimationPlayer = rig["clips"]
	var animation: AnimationComponent = rig["animation"]
	var parent := Node2D.new()
	root.add_child(parent)
	animation.effect_parent = parent

	animation.play_dash(Vector2.RIGHT)
	_check(clips.current_animation == "dash", "animation: the dash clip plays")
	_check(parent.get_child_count() == 0, "animation: with no effect scene, no effect is born")

	animation.dash_effect_scene = load(DASH_EFFECT) as PackedScene
	_check(animation.dash_effect_scene != null, "animation: the dash effect scene loads")
	var cases := [
		[Vector2.RIGHT, 0.0, "right"],
		[Vector2.DOWN, PI / 2.0, "down"],
		[Vector2.UP, -PI / 2.0, "up"],
		[Vector2.LEFT, PI, "left"],
		[Vector2(-1.0, 1.0), PI / 2.0, "down-left (down wins)"],
		[Vector2.ZERO, 0.0, "no direction"],
	]
	for item in cases:
		var before := parent.get_child_count()
		animation.play_dash(item[0])
		_check(parent.get_child_count() == before + 1, "animation: the dash effect is born (%s)" % item[2])
		var effect := parent.get_child(parent.get_child_count() - 1) as Node2D
		_check(effect != null and absf(angle_difference(effect.rotation, item[1])) < 0.001, "animation: the dash effect turns %s" % item[2])
	parent.free()
	body.free()


# --------------------------------------------------------- AttackComponent
func _attack_component() -> void:
	var attack := AttackComponent.new()
	root.add_child(attack)
	var started: Array[Vector2] = []
	var finished := [0]
	attack.attack_started.connect(func(at: Vector2) -> void: started.append(at))
	attack.attack_finished.connect(func() -> void: finished[0] += 1)

	attack.finish_attack()
	_check(finished[0] == 0 and not attack.attacking, "attack: finishing with no attack does nothing")
	attack.request_attack(Vector2(10.0, 20.0))
	_check(attack.attacking and attack.target_position == Vector2(10.0, 20.0), "attack: an attack starts at the target")
	attack.request_attack(Vector2(-5.0, 0.0))
	_check(started.size() == 2 and attack.target_position == Vector2(-5.0, 0.0), "attack: asking again restarts it at the new target")
	attack.finish_attack()
	_check(not attack.attacking and finished[0] == 1, "attack: the attack finishes")
	attack.finish_attack()
	_check(finished[0] == 1, "attack: it finishes only once")
	attack.free()


# -------------------------------------------------------------- PlayerBase
func _player_base() -> void:
	_release_inputs()
	var scene := load("res://entities/player/base/player_base.tscn") as PackedScene
	var player := scene.instantiate() as PlayerBase
	player.vocation_data = load("res://entities/player/vocations/knight.tres") as VocationData
	root.add_child(player)
	# The engine must not step the pieces as well: this test does it by hand.
	player.input.set_process(false)
	player.movement.set_process(false)

	_check(player.get_node_or_null("MovementComponent") == player.movement, "player base: has its MovementComponent")
	_check(player.get_node_or_null("AnimationComponent") == player.animation, "player base: has its AnimationComponent")
	_check(player.get_node_or_null("AttackComponent") == player.attack, "player base: has its AttackComponent")
	_check(player.get_node_or_null("InputComponent") == player.input, "player base: has its InputComponent")
	_check(player.movement.body == player and player.movement.stats == player.stats, "player base: movement knows the body and the stats")
	_check(player.animation.sprite == player.character_sprite, "player base: the animation uses the character sprite")
	_check(_near(player.movement.max_speed, 75.0), "player base: the knight walks at the vocation speed")

	player.input.move_requested.emit(Vector2.RIGHT)
	_check(player.movement.direction == Vector2.RIGHT, "player base: the input steers the movement")
	player.movement.step(0.1)
	_check(player.movement.velocity.x > 50.0, "player base: the player speeds up")
	_check(player.state == StateMachine.State.MOVING, "player base: walking sets the MOVING state")
	_check(_playing(player.character_sprite) == "walkright", "player base: walking plays the walk animation")
	player.input.move_requested.emit(Vector2.ZERO)
	for _i in 12:
		player.movement.step(0.1)
	_check(player.state == StateMachine.State.IDLE, "player base: stopped, the state goes back to IDLE")
	_check(_playing(player.character_sprite) == "idleright", "player base: stands facing the last way")

	player.input.move_requested.emit(Vector2.LEFT)
	player.input.dash_requested.emit()
	_check(player.movement.dashing and player.animation.locked, "player base: the dash locks the animation")
	for _i in 3:
		player.movement.step(0.15)
	_check(not player.movement.dashing and not player.animation.locked, "player base: the dash ends and frees the animation")
	player.input.move_requested.emit(Vector2.ZERO)
	for _i in 12:
		player.movement.step(0.1)

	player.play_attack(player.global_position + Vector2(0.0, -80.0))
	_check(player.attack.attacking and player.state == StateMachine.State.ATTACKING, "player base: an attack sets the ATTACKING state")
	_check(_playing(player.character_sprite) == "attackup", "player base: the attack turns to the target")
	player.input.move_requested.emit(Vector2.RIGHT)
	player.movement.step(0.1)
	_check(player.state == StateMachine.State.ATTACKING, "player base: walking does not end the attack")
	player.character_sprite.animation_finished.emit()
	_check(not player.attack.attacking and player.state == StateMachine.State.IDLE, "player base: the attack ends with its animation")

	player.apply_spell_buff(1.0, 0.0, 1.2, 0.0)
	_check(_near(player.movement.max_speed, 90.0), "player base: a speed spell makes the player faster")
	player.free()

	var remote := scene.instantiate() as PlayerBase
	remote.control_movement = false
	root.add_child(remote)
	_check(remote.input == null and remote.get_node_or_null("InputComponent") == null, "player base: control_movement off, no input component")
	remote.movement.set_process(false)
	remote.movement.set_direction(Vector2.UP)
	remote.movement.step(0.1)
	_check(remote.movement.velocity.y < 0.0, "player base: another emitter can steer the player")
	remote.free()


# ------------------------------------------------------------- Player scene
## A GM (the server says so in active_player) takes no damage and hits harder.
func _game_master() -> void:
	var api := root.get_node("ApiClient")
	var damage := {}
	for gm in [false, true]:
		api.token = "teste"
		api.active_player = {"id": 1, "isGm": gm}
		_check(api.is_gm() == gm, "gm: only the server's word counts")
		var player: PlayerBase = (load("res://entities/player/scenes/player.tscn") as PackedScene).instantiate() as PlayerBase
		player.town_mode = true
		root.add_child(player)
		var health: HealthComponent = player.health_component
		health.damage(5.0)
		_check(is_equal_approx(health.current_health, health.max_health) == gm, "gm: only a GM takes no damage")
		damage[gm] = player.damage_multiplier
		player.queue_free()
		await process_frame
	_check(damage[true] > damage[false] * 5.0, "gm: a GM hits much harder")
	api.active_player = {}
	api.token = ""


func _player_scene() -> void:
	_release_inputs()
	var inventory := root.get_node("PlayerInventory")
	inventory.equipment = {}
	var scene := load("res://entities/player/scenes/player.tscn") as PackedScene
	# Not typed as Player: player.gd uses the ClassManager autoload, which a
	# --script test cannot see while it is being compiled.
	var player: PlayerBase = scene.instantiate() as PlayerBase
	var is_player := player != null and (player.get_script() as Script).get_global_name() == &"Player"
	_check(is_player, "player: the scene opens as a Player")
	if not is_player:
		return
	player.town_mode = true
	root.add_child(player)
	player.input.set_process(false)
	player.movement.set_process(false)

	_check(player.get_node_or_null("VelocityComponent") == null and player.get_node_or_null("DashComponent") == null, "player: the old speed and dash nodes are gone")
	_check(player.get("velocity_component") == null and player.get("dash_component") == null, "player: the old speed and dash members are gone")
	_check(player.input != null and player.input.mobile_controls == player.mobile_controls, "player: the touch stick feeds the input component")
	_check(player.animation.sprite == player.player_texture, "player: the animation uses the PlayerTexture")
	_check(player.animation.visuals == player.get_node("Visuals"), "player: the animation uses the Visuals node")
	_check(player.animation.animation_player != null and player.animation.animation_player.has_animation("dash"), "player: the animation finds the AnimationPlayer clips")
	_check(player.animation.dash_effect_scene != null, "player: the dash effect comes from the scene")
	_check(player.movement.body == player and player.movement.stats == player.stats, "player: movement is wired to the body and the stats")

	# Autoloads and the scripts that use them (TalentTree uses ClassManager) are
	# reached at run time: a --script test is compiled before the autoloads exist.
	var vocation: VocationData = root.get_node("ClassManager").current_class.vocation_data
	var talent_tree: GDScript = load("res://abilities/talents/talent_tree.gd")
	_check(_near(player.movement.max_speed, player.stats.movement_speed), "player: one source for the speed")
	if talent_tree.current_bonuses().is_empty():
		_check(_near(player.movement.max_speed, vocation.movement_speed), "player: with no talents or gear, the speed is the vocation's")

	var upgrade := AbilityUpgrade.new()
	upgrade.id = "player_speed"
	var speed := player.movement.max_speed
	player.on_ability_upgrade_added(upgrade, {"player_speed": {"quantity": 2}})
	_check(_near(player.movement.max_speed, speed * 1.2), "player: each speed upgrade adds 10% of the speed")
	player.apply_spell_buff(1.0, 0.0, 1.15, 0.0)
	_check(_near(player.movement.max_speed, speed * 1.2 * 1.15), "player: a speed spell stacks on top, and it moves the player")

	var health: HealthComponent = player.health_component
	var life := health.current_health
	player.movement.start_dash()
	player.on_body_entered(player)
	_check(player.number_colliding_bodies == 1 and health.current_health == life, "player: no contact damage during the dash")
	for _i in 3:
		player.movement.step(0.15)
	player.damage_interval_timer.stop()
	player.on_damage_interval_timer_timeout()
	var touch := DamageCalculator.soften(1.0, player.stats.defense)
	_check(touch >= 0.5 and touch <= 1.0, "player: the armor takes off at most half of a touch")
	_check(_near(health.current_health, life - touch, 0.001), "player: a monster still touching after the dash hurts")
	player.on_body_exited(player)
	_check(player.number_colliding_bodies == 0, "player: the monster that left no longer counts")
	_check(player.get_node("Visuals").modulate.g < 0.9, "player: the hit flashes the body red")

	# Let the deferred death check run while the player is still in the tree.
	await process_frame
	player.queue_free()
	await process_frame


# ------------------------------------------------------------------ helpers
func _playing(sprite: AnimatedSprite2D) -> String:
	return String(sprite.animation)


func _frames(names: Array) -> SpriteFrames:
	var frames := SpriteFrames.new()
	var texture := PlaceholderTexture2D.new()
	for animation_name in names:
		frames.add_animation(animation_name)
		frames.add_frame(animation_name, texture)
	return frames


## A body with a sprite, a Visuals node and an AnimationComponent wired to them.
## With_clips adds an AnimationPlayer with "dash", "idle" and "walk" clips.
func _animation_rig(frames: SpriteFrames, with_clips: bool) -> Dictionary:
	var body := Node2D.new()
	var visuals := Node2D.new()
	var sprite := AnimatedSprite2D.new()
	var animation := AnimationComponent.new()
	body.add_child(visuals)
	visuals.add_child(sprite)
	body.add_child(animation)
	var clips: AnimationPlayer = null
	if with_clips:
		clips = AnimationPlayer.new()
		var library := AnimationLibrary.new()
		for clip_name in ["dash", "idle", "walk"]:
			var clip := Animation.new()
			clip.length = 0.5
			library.add_animation(clip_name, clip)
		clips.add_animation_library("", library)
		body.add_child(clips)
	root.add_child(body)
	sprite.sprite_frames = frames
	animation.sprite = sprite
	animation.visuals = visuals
	animation.animation_player = clips
	animation.origin = body
	animation.effect_parent = body
	return {"body": body, "visuals": visuals, "sprite": sprite, "animation": animation, "clips": clips}
