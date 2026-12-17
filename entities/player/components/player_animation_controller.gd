extends Node
class_name PlayerAnimationController

## Controlador de animação do jogador.
## Extrai a lógica de animação do Player para um componente separado,
## seguindo o princípio de responsabilidade única.

@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var visuals: Node2D = get_node_or_null("Visuals")

var player_texture: AnimatedSprite2D
var _is_attacking: bool = false
var _is_hurt: bool = false
var _facing_direction: String = "down"

signal animation_finished(anim_name: StringName)
signal attack_started
signal attack_ended
signal hurt_started
signal hurt_ended

func _ready() -> void:
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)

## Reproduz a animação de movimento ou idle com base na direção.
func play_animation(direction: Vector2, max_speed: float = 40.0) -> void:
	if player_texture == null:
		return
	if _is_attacking or _is_hurt:
		return

	var is_moving := direction.length_squared() > 4.0
	var animation_name: String

	if player_texture.has_directional_animations():
		if is_moving:
			_facing_direction = _get_direction_suffix(direction)
			animation_name = ("walk" if is_moving else "idle") + _facing_direction
			if animation_player != null:
				animation_player.stop()
		else:
			animation_name = "walk" if is_moving else "idle"
		player_texture.speed_scale = clampf(
			direction.length() / maxf(float(max_speed), 1.0), 0.7, 1.35
		) if is_moving else 1.0
		if player_texture.animation != animation_name or not player_texture.is_playing():
			if player_texture.sprite_frames.has_animation(animation_name):
				player_texture.play(animation_name)
	else:
		animation_name = "walk" if is_moving else "idle"
		if animation_player != null and (animation_player.current_animation != animation_name or not animation_player.is_playing()):
			animation_player.play(animation_name)

	if player_texture.has_directional_animations():
		if visuals != null:
			visuals.scale = Vector2.ONE
	else:
		if visuals != null:
			var move_sign: float = sign(direction.x)
			if move_sign != 0:
				visuals.scale = Vector2(move_sign, 1)

## Reproduz a animação de ataque em direção a uma posição.
func play_attack(target_position: Vector2) -> void:
	if player_texture == null:
		return
	var origin := Vector2.ZERO
	var body := get_parent() as Node2D
	if body != null:
		origin = body.global_position
	var target_direction := target_position - origin
	var attack_animation := "attack"
	if player_texture.has_directional_animations():
		_facing_direction = _get_direction_suffix(target_direction)
		attack_animation += _facing_direction
	if not player_texture.sprite_frames.has_animation(attack_animation):
		return

	if not player_texture.has_directional_animations():
		var direction_x: float = sign(target_direction.x)
		if direction_x != 0 and visuals != null:
			visuals.scale = Vector2(direction_x, 1)

	_is_attacking = true
	if animation_player != null:
		animation_player.stop()
	player_texture.position = Vector2.ZERO
	player_texture.rotation = 0.0
	player_texture.scale = Vector2.ONE
	player_texture.speed_scale = 1.0
	player_texture.play(attack_animation)
	attack_started.emit()

## Finaliza o estado de ataque (chamado quando a animação termina).
func finish_attack() -> void:
	_is_attacking = false
	attack_ended.emit()

## Finaliza o estado de hurt (chamado quando a animação termina).
func finish_hurt() -> void:
	_is_hurt = false
	hurt_ended.emit()

## Reproduz a animação de dano (hitflash).
func play_hurt() -> void:
	if player_texture == null or visuals == null:
		return
	if _is_attacking or not player_texture.has_directional_animations():
		return

	var hurt_animation := "hitflash" + _facing_direction
	if player_texture.sprite_frames.has_animation(hurt_animation):
		_is_hurt = true
		player_texture.speed_scale = 1.0
		player_texture.play(hurt_animation)
		hurt_started.emit()

	# Feedback visual de dano (flash vermelho).
	var original_modulate := visuals.modulate
	var tween := create_tween()
	tween.tween_property(visuals, "modulate", Color(1.0, 0.45, 0.45), 0.06)
	tween.tween_property(visuals, "modulate", original_modulate, 0.12)

## Retorna o sufixo direcional para animações.
func _get_direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"

## Callback interno quando uma animação do AnimationPlayer termina.
func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name.begins_with("attack"):
		finish_attack()
	elif anim_name.begins_with("hitflash"):
		finish_hurt()
	animation_finished.emit(anim_name)
