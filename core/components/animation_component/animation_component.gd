class_name AnimationComponent
extends Node
## Escolhe a animação do sprite pela direção e pelo estado: parado, andando,
## atacando, machucado e dash. Sprites com animações direcionais ("walkdown",
## "attackleft"...) usam o sufixo da direção. Os que só têm "idle" e "walk"
## espelham o corpo e tocam o movimento pelo AnimationPlayer.

## Uma animação do sprite terminou (com o nome dela).
signal animation_finished(animation_name: StringName)

## Efeito que nasce no dash: uma cena com um método play().
@export var dash_effect_scene: PackedScene

## O sprite que mostra o personagem.
var sprite: AnimatedSprite2D = null:
	set(value):
		if is_instance_valid(sprite) and sprite.animation_finished.is_connected(_on_sprite_animation_finished):
			sprite.animation_finished.disconnect(_on_sprite_animation_finished)
		sprite = value
		if is_instance_valid(sprite):
			sprite.animation_finished.connect(_on_sprite_animation_finished)
## O nó que espelha para a esquerda e a direita nos sprites sem direção e que
## pisca de vermelho ao levar dano.
var visuals: Node2D = null
## Movimento do corpo (idle, walk, dash) dos sprites sem direção.
var animation_player: AnimationPlayer = null
## O corpo, para saber para que lado olhar ao atacar. Sem ele, vale o pai.
var origin: Node2D = null
## Onde nasce o efeito do dash. Sem ele, vale o pai.
var effect_parent: Node = null
## Travada (durante o dash), não troca entre parado e andando.
var locked: bool = false

var _is_attacking: bool = false
var _is_hurt: bool = false
var _facing: String = "down"


## "up", "down", "left" ou "right": o lado para onde o personagem olha.
var facing: String:
	get:
		return _facing


## As quatro direções, pelo eixo que mais pesa.
static func direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"


func has_directional_animations() -> bool:
	return sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idledown")


## Um golpe ou um machucado está tocando e não pode ser cortado.
func is_busy() -> bool:
	return _is_attacking or _is_hurt


## Parado ou andando, pela velocidade. reference_speed é a velocidade máxima, que
## decide o quão rápido o passo toca.
func play_movement(velocity: Vector2, reference_speed: float) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var directional := has_directional_animations()
	if not locked and not is_busy():
		var is_moving := velocity.length_squared() > 4.0
		var animation_name: String
		if directional:
			if is_moving:
				_facing = direction_suffix(velocity)
			animation_name = ("walk" if is_moving else "idle") + _facing
			if animation_player != null:
				animation_player.stop()
		else:
			animation_name = "walk" if is_moving else "idle"
		sprite.speed_scale = clampf(velocity.length() / maxf(reference_speed, 1.0), 0.7, 1.35) if is_moving else 1.0
		if sprite.animation != animation_name or not sprite.is_playing():
			if sprite.sprite_frames.has_animation(animation_name):
				sprite.play(animation_name)
		if not directional and animation_player != null and animation_player.has_animation(animation_name) \
				and (animation_player.current_animation != animation_name or not animation_player.is_playing()):
			animation_player.play(animation_name)
	_face_visuals(velocity.x, directional)


## O golpe virado para uma posição do mundo. Devolve false se o sprite não tem a
## animação de ataque, e então nada fica preso.
func play_attack(target_position: Vector2) -> bool:
	if sprite == null or sprite.sprite_frames == null:
		return false
	var to_target := target_position - _origin_position()
	var directional := has_directional_animations()
	var attack_animation := "attack"
	if directional:
		_facing = direction_suffix(to_target)
		attack_animation += _facing
	if not sprite.sprite_frames.has_animation(attack_animation):
		return false
	if not directional and visuals != null:
		var side := signf(to_target.x)
		if side != 0.0:
			visuals.scale = Vector2(side, 1.0)
	_is_attacking = true
	# The blow cuts the hurt animation, which then never says it ended.
	_is_hurt = false
	if animation_player != null:
		animation_player.stop()
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	sprite.speed_scale = 1.0
	sprite.play(attack_animation)
	return true


## Pisca de vermelho e, se não está atacando, toca o "hitflash" do lado atual.
func play_hurt() -> void:
	if visuals != null:
		var flash := create_tween()
		visuals.modulate = Color(1.0, 0.45, 0.45)
		flash.tween_property(visuals, "modulate", Color.WHITE, 0.25)
	if sprite == null or _is_attacking or not has_directional_animations():
		return
	var hurt_animation := "hitflash" + _facing
	if sprite.sprite_frames.has_animation(hurt_animation):
		_is_hurt = true
		sprite.speed_scale = 1.0
		sprite.play(hurt_animation)


## O movimento do dash e o efeito atrás do personagem, virado para onde ele vai.
func play_dash(direction: Vector2) -> void:
	if animation_player != null and animation_player.has_animation("dash"):
		animation_player.play("dash")
	if dash_effect_scene == null:
		return
	var parent := effect_parent if effect_parent != null else get_parent()
	var effect := dash_effect_scene.instantiate() as Node2D
	if parent == null or effect == null:
		return
	effect.rotate(_dash_rotation(direction))
	parent.add_child(effect)
	if effect.has_method("play"):
		effect.call("play")


## O efeito do dash é desenhado para a direita; gira para baixo, cima e esquerda.
func _dash_rotation(direction: Vector2) -> float:
	var sign_x := signf(direction.x)
	var sign_y := signf(direction.y)
	if sign_y == 1.0:
		return deg_to_rad(90.0)
	if sign_y == -1.0:
		return deg_to_rad(-90.0)
	if sign_x == -1.0:
		return deg_to_rad(-180.0)
	return 0.0


func _face_visuals(horizontal: float, directional: bool) -> void:
	if visuals == null:
		return
	if directional:
		visuals.scale = Vector2.ONE
	else:
		var move_sign := signf(horizontal)
		if move_sign != 0.0:
			visuals.scale = Vector2(move_sign, 1.0)


func _origin_position() -> Vector2:
	var node := origin if origin != null else get_parent() as Node2D
	return node.global_position if node != null else Vector2.ZERO


func _on_sprite_animation_finished() -> void:
	var finished: StringName = sprite.animation
	if finished.begins_with("attack"):
		_is_attacking = false
	elif finished.begins_with("hitflash"):
		_is_hurt = false
	animation_finished.emit(finished)
