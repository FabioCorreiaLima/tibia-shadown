extends EntityBase
class_name PlayerBase

@export var vocation_data: VocationData
@export var spell_caster: SpellCasterComponent
@export var character_sprite: AnimatedSprite2D
@export var portrait_sprite: Sprite2D
@export var control_movement: bool = true

var _vocation_initialized: bool = false


func _ready() -> void:
	super._ready()
	if spell_caster == null:
		spell_caster = get_node_or_null("SpellCaster") as SpellCasterComponent
	if character_sprite == null:
		character_sprite = get_node_or_null("Visuals/Texture") as AnimatedSprite2D
	if portrait_sprite == null:
		portrait_sprite = get_node_or_null("Visuals/Portrait") as Sprite2D
	if vocation_data != null:
		apply_vocation(vocation_data)
		add_to_group("player")


func _physics_process(_delta: float) -> void:
	if not control_movement or not _vocation_initialized or _is_dead:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * base_movement_speed * movement_multiplier
	set_state(EntityState.MOVING if not direction.is_zero_approx() else EntityState.IDLE)
	move_and_slide()
	_play_movement_animation(direction)


func apply_vocation(data: VocationData) -> void:
	if data == null:
		push_error("PlayerBase cannot apply an empty VocationData resource.")
		return
	vocation_data = data
	base_max_health = data.max_health
	base_max_mana = data.max_mana
	mana_regeneration = data.mana_regeneration
	base_movement_speed = data.movement_speed
	base_defense = data.defense
	current_health = base_max_health
	current_mana = base_max_mana
	if character_sprite != null and data.sprite_frames != null:
		character_sprite.sprite_frames = data.sprite_frames
		character_sprite.visible = true
		if portrait_sprite != null:
			portrait_sprite.visible = false
		if data.sprite_frames.has_animation("idledown"):
			character_sprite.play("idledown")
		elif data.sprite_frames.has_animation("idle"):
			character_sprite.play("idle")
	elif portrait_sprite != null and data.texture != null:
		if data.texture_region.size == Vector2.ZERO:
			portrait_sprite.texture = data.texture
		else:
			var atlas := AtlasTexture.new()
			atlas.atlas = data.texture
			atlas.region = data.texture_region
			portrait_sprite.texture = atlas
		portrait_sprite.visible = true
		if character_sprite != null:
			character_sprite.visible = false
	if spell_caster != null:
		spell_caster.configure(data.spells, self, &"enemy")
	_update_health_bar()
	_vocation_initialized = true


func take_damage(amount: float, element: int = -1) -> float:
	var legacy_health := get_node_or_null("HealthComponent")
	if legacy_health == null or not legacy_health.has_method("damage"):
		return super.take_damage(amount, element)
	if _is_dead or amount <= 0.0 or is_element_immune(element):
		return 0.0
	var applied_damage := maxf(amount - maxf(base_defense + bonus_defense, 0.0), 0.0)
	if applied_damage <= 0.0:
		return 0.0
	legacy_health.call("damage", applied_damage)
	return applied_damage


func heal(amount: float) -> float:
	var legacy_health := get_node_or_null("HealthComponent")
	if legacy_health == null or not legacy_health.has_method("heal"):
		return super.heal(amount)
	if _is_dead or amount <= 0.0:
		return 0.0
	var previous_health := float(legacy_health.get("current_health"))
	legacy_health.call("heal", amount)
	return float(legacy_health.get("current_health")) - previous_health


func _play_movement_animation(direction: Vector2) -> void:
	if character_sprite == null or character_sprite.sprite_frames == null:
		return
	var animation_name := "walk" if direction.length_squared() > 0.0 else "idle"
	if character_sprite.sprite_frames.has_animation("idledown"):
		if direction.length_squared() > 0.0:
			animation_name += _direction_suffix(direction)
		else:
			animation_name = "idledown"
	if character_sprite.sprite_frames.has_animation(animation_name) \
	and character_sprite.animation != animation_name:
		character_sprite.play(animation_name)


func _direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"
