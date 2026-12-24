extends SceneTree
## Every monster of the game stands in the size of its class, whatever the size
## of its drawing, with the feet on the ground; and a dead one leaves a body that
## goes away by itself.
# Run: godot --headless --path . --script res://tests/enemy_figure_test.gd

const ENEMY := "res://entities/enemies/scenes/animated_enemy.tscn"
## The widest a monster may be, seen from any side.
const WIDEST := 110.0

## How high a beast may jump before it lands on its back.
const HOP := 60.0

var failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	var layer := Node2D.new()
	layer.add_to_group(&"entities_layer")
	root.add_child(layer)
	var balance := StageBalance.new(1, [] as Array[Dictionary])
	for entry: Dictionary in creatures.roster_by_id().values():
		var enemy: Node2D = (load(ENEMY) as PackedScene).instantiate()
		enemy.configure_imported_profile(entry, creatures.frames_for(entry["family"]), balance)
		layer.add_child(enemy)
		enemy.set_physics_process(false)
		_check_size(enemy, str(entry["id"]))
		enemy.free()

	_check_styles(creatures)
	await _check_death(creatures, balance, layer, "orcwarrior", "idle")
	for id in ["jackal", "stonegolem", "bloodslime", "firesprite"]:
		await _check_death(creatures, balance, layer, id, "idle")
	await _check_death(creatures, balance, layer, "darkmage", "death")

	if failures == 0:
		print("ENEMY_FIGURE_TEST_PASSED")
	quit(0 if failures == 0 else 1)


func _check_size(enemy: Node2D, who: String) -> void:
	var sprite: AnimatedSprite2D = enemy.sprite
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	var drawn := frame.get_image().get_used_rect()
	var family := EnemyAttackProfile.for_family(enemy._profile.family, enemy._profile.small)
	var tall := drawn.size.y * sprite.scale.y
	_check(is_equal_approx(tall, EnemyFigure.HEIGHTS[family.size]), "%s: %d px de altura" % [who, tall])
	_check(drawn.size.x * sprite.scale.x <= WIDEST, "%s: largo demais" % who)
	var feet := sprite.position.y + (drawn.end.y - frame.get_height() * 0.5) * sprite.scale.y
	_check(is_equal_approx(feet, EnemyFigure.FEET), "%s: pés em %.1f" % [who, feet])


## A name typed wrong would only fall to its side, and nobody would notice.
func _check_styles(creatures: GDScript) -> void:
	for style: StringName in DeathStyle.STYLES:
		for family: String in DeathStyle.STYLES[style]:
			var frames: SpriteFrames = creatures.frames_for(family)
			_check(frames != null and DeathStyle.of(frames) == style, "%s: não existe ou não morre como '%s'" % [family, style])


func _check_death(creatures: GDScript, balance: StageBalance, layer: Node2D, id: String, pose: String) -> void:
	var entry: Dictionary = creatures.roster_by_id()[id]
	var enemy: Node2D = (load(ENEMY) as PackedScene).instantiate()
	enemy.configure_imported_profile(entry, creatures.frames_for(entry["family"]), balance)
	layer.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.global_position = Vector2(50, 70)
	enemy.health_component.damage(1.0e9)
	for i in 3:
		await process_frame
	_check(not is_instance_valid(enemy), id + ": sai da fase ao morrer")
	var body: Node2D
	for child in layer.get_children():
		if child is Corpse:
			body = child
	_check(body != null and body.global_position.x == 50.0 and absf(body.global_position.y - 70.0) < HOP, id + ": o corpo fica onde caiu")
	if body == null:
		return
	var drawing := body.get_child(0) as AnimatedSprite2D
	_check(str(drawing.animation) == pose + ("left" if DeathStyle.of(drawing.sprite_frames) == DeathStyle.FLIP else "down"), "%s: corpo em '%s'" % [id, drawing.animation])
	await create_timer(2.0).timeout
	_check(not is_instance_valid(body), id + ": o corpo some")
