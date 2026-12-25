class_name RemoteCharacter
extends Node2D
## Another player's character as this game draws it, in town and in the arena:
## it walks to where the server last saw it.

const FOLLOW_SPEED := 10.0

var sprite := AnimatedSprite2D.new()
var _animation := "idledown"
var _vocation := ""


## `state` has {name, vocation, outfit, pos}, as ServerMessages.remote_player gives.
func _init(state: Dictionary) -> void:
	position = state.get("pos", Vector2.ZERO)
	add_child(TownSprites.shadow(10.0))
	_vocation = str(state.get("vocation", ""))
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -14)
	sprite.animation_finished.connect(_on_animation_finished)
	add_child(sprite)
	wear(str(state.get("outfit", "")))
	add_child(TownSprites.name_tag(str(state.get("name", "")), TownSprites.vocation_color(_vocation), -50))


func wear(outfit: String) -> void:
	Outfits.dress(sprite, sprite, _vocation, ApiClient.outfits.catalog, outfit)


## Called every frame with the latest place and animation ("walkright").
func follow(target: Vector2, animation: String, delta: float) -> void:
	position = position.lerp(target, clampf(delta * FOLLOW_SPEED, 0.0, 1.0))
	if not animation.is_empty():
		_animation = animation
	if not is_attacking():
		_play(_animation)


func is_attacking() -> bool:
	return sprite.is_playing() and str(sprite.animation).begins_with("attack")


## The blow, turned to a point of the world.
func play_attack(target_position: Vector2) -> void:
	var direction := AnimationComponent.direction_suffix(target_position - global_position)
	_animation = "idle" + direction
	sprite.stop()
	_play("attack" + direction)


func _play(animation: String) -> void:
	if sprite.sprite_frames.has_animation(animation) and (sprite.animation != animation or not sprite.is_playing()):
		sprite.play(animation)


func _on_animation_finished() -> void:
	_play(_animation)
