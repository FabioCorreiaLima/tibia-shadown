extends EntityBase
class_name PlayerBase
## Base do jogador: aplica a vocação e liga as peças que todo jogador tem. Quem
## decide o movimento é o InputComponent; o jogador remoto vai trocá-lo por outro
## emissor dos mesmos sinais (fase 7). Cada peça fala por sinais, e é aqui que
## elas se ligam umas às outras.
##
## Movimento (MovementComponent), animação (AnimationComponent) e ataque
## (AttackComponent) são criados aqui, como a EntityBase faz com a vida e a mana.

@export var vocation_data: VocationData
@export var spell_caster: SpellCasterComponent
@export var character_sprite: AnimatedSprite2D
@export var portrait_sprite: Sprite2D
## Desligado, o jogador não lê o teclado nem o toque (nenhum InputComponent).
@export var control_movement: bool = true
## Quanto mais alto, mais rápido o jogador pega velocidade.
@export var movement_acceleration: float = 30.0
## Efeito que nasce no dash: uma cena com um método play().
@export var dash_effect_scene: PackedScene

## Quem decide o movimento do jogador local. Fica nulo com control_movement desligado.
var input: InputComponent = null
var movement: MovementComponent = MovementComponent.new()
var animation: AnimationComponent = AnimationComponent.new()
var attack: AttackComponent = AttackComponent.new()


func _init() -> void:
	movement.name = "MovementComponent"
	animation.name = "AnimationComponent"
	attack.name = "AttackComponent"
	add_child(movement)
	add_child(animation)
	add_child(attack)


func _ready() -> void:
	super._ready()
	if spell_caster == null:
		spell_caster = get_node_or_null("SpellCaster") as SpellCasterComponent
	if character_sprite == null:
		character_sprite = get_node_or_null("Visuals/Texture") as AnimatedSprite2D
	if portrait_sprite == null:
		portrait_sprite = get_node_or_null("Visuals/Portrait") as Sprite2D
	_setup_components()
	if vocation_data != null:
		apply_vocation(vocation_data)
		add_to_group(Groups.PLAYER)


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
		spell_caster.configure(data.spells, self, Groups.ENEMY)
	_update_health_bar()


## As habilidades chamam isto quando atacam: o jogador olha para o alvo e toca o golpe.
func play_attack(target_position: Vector2) -> void:
	attack.request_attack(target_position)


## Liga as peças umas nas outras. Nenhuma conhece a outra; só esta função.
func _setup_components() -> void:
	movement.body = self
	movement.stats = stats
	movement.acceleration = movement_acceleration
	movement.moved.connect(_on_moved)
	movement.dashed.connect(_on_dashed)
	movement.dash_finished.connect(_on_dash_finished)

	var sprite := character_sprite
	if sprite == null:
		sprite = get_node_or_null("%PlayerTexture") as AnimatedSprite2D
	animation.sprite = sprite
	animation.visuals = visual_root as Node2D
	animation.animation_player = get_node_or_null("AnimationPlayer") as AnimationPlayer
	animation.origin = self
	animation.effect_parent = self
	animation.dash_effect_scene = dash_effect_scene
	animation.animation_finished.connect(_on_animation_finished)

	attack.attack_started.connect(_on_attack_started)

	if control_movement:
		input = InputComponent.new()
		input.name = "InputComponent"
		input.mobile_controls = get_node_or_null("MobileControls")
		# Lê a entrada antes do MovementComponent andar, no mesmo quadro (o
		# InputComponent nasce depois dele na árvore e, sem isto, atrasaria 1 quadro).
		input.process_priority = -1
		add_child(input)
		input.move_requested.connect(movement.set_direction)
		input.dash_requested.connect(movement.start_dash)


func _on_moved(current_velocity: Vector2) -> void:
	animation.play_movement(current_velocity, movement.max_speed)
	# Atacando ou atordoado, quem manda no estado é o ataque (ou o atordoamento).
	if state == StateMachine.State.ATTACKING or state == StateMachine.State.STUNNED:
		return
	set_state(StateMachine.State.MOVING if current_velocity.length_squared() > 4.0 else StateMachine.State.IDLE)


func _on_dashed(direction: Vector2) -> void:
	animation.locked = true
	animation.play_dash(direction)


func _on_dash_finished() -> void:
	animation.locked = false


func _on_attack_started(target_position: Vector2) -> void:
	if animation.play_attack(target_position):
		set_state(StateMachine.State.ATTACKING)
	else:
		attack.finish_attack()


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name.begins_with("attack"):
		attack.finish_attack()
		if state == StateMachine.State.ATTACKING:
			set_state(StateMachine.State.IDLE)
