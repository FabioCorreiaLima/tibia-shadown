class_name RaidBoss
extends RaidInvader
## The boss behind the portal of the world invasion: one of the stage bosses, with
## its own look, phases and attacks. As with every invader the server owns its
## place and its life; the attacks run on each player's game and hurt that player only.

const FEET_OFFSET := 2.0
## The strongest attack takes about this much life before the phase bonus,
## whichever boss comes, since players of any level defend the town.
const STRONGEST_HIT := 22.0

## How fast it catches up with where the server says it is.
const FOLLOW_SPEED := 8.0
const STANDING_STILL := 1.5
## A whole strike of the sheets of the bosses.
const ATTACK_SECONDS := 0.58

var boss_data: BossData
## Where the server last had it.
var place := Vector2.ZERO
var spell_caster: SpellCasterComponent
var _sprite: AnimatedSprite2D
var _phase := -1
var _attack_wait := 1.5
var _attack_left := 0.0
var _facing := "down"


func _ready() -> void:
	place = position
	super._ready()
	add_to_group(Groups.BOSS)
	spell_caster = SpellCasterComponent.new()
	spell_caster.name = "SpellCaster"
	add_child(spell_caster)
	_update_phase()


func set_life(hp: float, max_hp: float) -> void:
	super.set_life(hp, max_hp)
	_update_phase()


func _physics_process(delta: float) -> void:
	if boss_data == null or _hp <= 0.0:
		return
	_attack_wait = maxf(0.0, _attack_wait - delta)
	_attack_left = maxf(0.0, _attack_left - delta)
	var walking := position.distance_to(place) > STANDING_STILL
	position = position.lerp(place, clampf(delta * FOLLOW_SPEED, 0.0, 1.0))
	var player := Groups.first_player(self)
	if player != null:
		_face(player.global_position - global_position)
		if _attack_wait <= 0.0 and global_position.distance_to(player.global_position) <= boss_data.attack_range \
		and spell_caster.cast_next_available(player):
			_attack_wait = boss_data.attack_interval
			_attack_left = ATTACK_SECONDS
	_play("attack" if _attack_left > 0.0 else ("walk" if walking else "idle"))


## The last hit landed: leaves its body on the ground.
func fall() -> void:
	set_physics_process(false)
	remove_from_group(Groups.ENEMY)
	Corpse.leave(_sprite, get_parent(), global_position)
	visible = false


func _update_phase() -> void:
	if spell_caster == null or boss_data == null:
		return
	var wanted := 0
	for index in boss_data.phases.size():
		if _hp / _max <= boss_data.phases[index].minimum_health_fraction:
			wanted = index
	if wanted == _phase or boss_data.phases.is_empty():
		return
	_phase = wanted
	var phase := boss_data.phases[wanted]
	# Its life is the server's, so the spells that heal it stay out.
	var spells: Array[SpellData] = []
	for spell in phase.spells:
		if spell.damage > 0.0:
			spells.append(spell)
	base_damage_multiplier = phase.damage_multiplier * STRONGEST_HIT / _strongest_damage()
	spell_caster.configure(spells, self, Groups.PLAYER, boss_data.attack_range + 100.0)


func _strongest_damage() -> float:
	var strongest := 1.0
	for phase in boss_data.phases:
		for spell in phase.spells:
			strongest = maxf(strongest, spell.damage)
	return strongest


func _build_body() -> void:
	_body = Node2D.new()
	_body.name = "Visuals"
	add_child(_body)
	visual_root = _body
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Texture"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = boss_data.sprite_frames
	_sprite.modulate = boss_data.sprite_tint
	_body.scale = Vector2.ONE * boss_data.sprite_scale
	_body.add_child(_sprite)
	_play("idle")
	var figure := _place_feet()
	_add_hit_areas(maxf(figure.x * 0.35, 12.0), Vector2(maxf(figure.x * 0.8, 24.0), maxf(figure.y, 30.0)), -figure.y * 0.5)
	_add_life_bar(56.0, -figure.y - 10.0)
	var boss_name := Label.new()
	boss_name.name = "BossName"
	boss_name.text = boss_data.display_name
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.add_theme_font_size_override("font_size", 11)
	boss_name.add_theme_color_override("font_color", Color("#F2D27A"))
	boss_name.add_theme_color_override("font_outline_color", Color("#140E16"))
	boss_name.add_theme_constant_override("outline_size", 4)
	boss_name.size = Vector2(200, 14)
	boss_name.position = Vector2(-100, -figure.y - 28.0)
	boss_name.z_index = 21
	add_child(boss_name)


## Puts the drawn feet on the boss's position and returns the size of the figure.
func _place_feet() -> Vector2:
	var frame := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
	if frame == null:
		return Vector2(40, 48)
	var size := frame.get_size()
	var used := Rect2(Vector2.ZERO, size)
	var image := frame.get_image()
	if image != null and image.get_used_rect().size != Vector2i.ZERO:
		used = Rect2(image.get_used_rect())
	_sprite.position.y = -(used.end.y - size.y * 0.5) + FEET_OFFSET
	return used.size * boss_data.sprite_scale


func _face(offset: Vector2) -> void:
	if absf(offset.x) >= absf(offset.y):
		_facing = "left" if offset.x < 0.0 else "right"
	else:
		_facing = "up" if offset.y < 0.0 else "down"
	if _sprite.sprite_frames.has_animation("idle"):
		_sprite.flip_h = offset.x < 0.0


func _play(base: String) -> void:
	for animation in [base, base + _facing, "idle", "idle" + _facing]:
		if _sprite.sprite_frames.has_animation(animation):
			if _sprite.animation != animation or not _sprite.is_playing():
				_sprite.play(animation)
			return
