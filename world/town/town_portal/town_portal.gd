class_name TownPortal
extends Node2D
## The portal of the town. It sleeps until a hunt is picked with the guard;
## then it opens in the colour of the stage, and whoever climbs its steps
## vanishes into it. It only says when that happens; the town enters the stage.

## The player went through: {scene, id, danger, offline} of the hunt.
signal entered(trip: Dictionary)
## The player climbed the steps with no hunt picked.
signal found_asleep

## Where the player is on the steps, from the foot of the arch.
const STEPS := Rect2(-28, -12, 56, 28)
const INSIDE := Vector2(0, -34)
## The sign hangs in the opening: higher up, the panel at the top of the screen covers it.
const SIGN_Y := -66.0
## Where the player lands when the server refuses the hunt.
const DOORSTEP := Vector2(0, 48)
const WALK_IN_SECONDS := 0.7

var _player: Node2D
var _gate: PortalGate
var _sign: Label
var _trip: Dictionary = {}
var _on_steps := false
var _walking_in: Tween


## `art` is the "portal_art" entry of hub_layout.json.
func setup(player: Node2D, art: Dictionary) -> void:
	_player = player
	_gate = PortalGate.new()
	_gate.name = "Gate"
	add_child(_gate)
	_gate.setup(art)
	_sign = TownSprites.name_tag("", Color("#EAF6FF"), SIGN_Y)
	_sign.name = "Sign"
	add_child(_sign)
	close()


func is_open() -> bool:
	return not _trip.is_empty()


## Opens the way to this stage; picking another one just changes it. With
## `offline` the character hunts there alone while the player is away.
func open(stage: Dictionary, danger: int, offline: bool = false) -> void:
	_trip = {"scene": str(stage["scene"]), "id": str(stage["id"]), "danger": danger, "offline": offline}
	_sign.text = str(stage["title"])
	_gate.wake(StageRegistry.portal_theme(_trip["id"]))
	_on_steps = false


func close() -> void:
	_trip = {}
	_sign.text = "Portal"
	_gate.sleep()


## The server refused the hunt, or it goes on offline: the player stands in
## front of the arch again and the portal closes.
func turn_back() -> void:
	if _walking_in != null:
		_walking_in.kill()
		_walking_in = null
	_player.position = position + DOORSTEP
	_player.modulate.a = 1.0
	_player.z_index = 0
	close()


func _process(_delta: float) -> void:
	if _walking_in != null or not is_instance_valid(_player):
		return
	var was_there := _on_steps
	_on_steps = STEPS.has_point(to_local(_player.global_position))
	if was_there or not _on_steps:
		return
	if is_open():
		_walk_in()
	else:
		found_asleep.emit()


## The last steps into the whirl, vanishing on the way.
func _walk_in() -> void:
	# In front of the arch, though its foot is further down.
	_player.z_index = 1
	_walking_in = create_tween().set_parallel()
	_walking_in.tween_property(_player, "position", position + INSIDE, WALK_IN_SECONDS)
	_walking_in.tween_property(_player, "modulate:a", 0.0, WALK_IN_SECONDS * 0.6).set_delay(WALK_IN_SECONDS * 0.4)
	PortalEffects.teleport(_player.get_parent(), _gate.theme, position + INSIDE)
	entered.emit(_trip)
