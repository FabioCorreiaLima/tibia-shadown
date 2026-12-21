class_name TownPortal
extends Node2D
## The portal of the town and the trips that leave from it: the local
## player's countdown and the ones of other players. It only says when the
## time is up; the town enters the stage.

## The countdown ended with the player still close: time to go.
signal departed(scene_path: String, stage_id: String, danger: int)
## The player walked away, so the trip was cancelled.
signal walked_away

const PORTAL_TEXTURE := preload("res://world/town/art/portal.png")
## Seconds between choosing a hunt and going through the portal. Walking
## away from the portal or pressing Cancelar stops it.
const DEPARTURE_SECONDS := 3.0
const DEPARTURE_REACH := 140.0

var _player: Node2D
var _departures: PortalDepartures
var _trip: Dictionary = {}   # {scene, id, danger} while the local countdown runs


func setup(player: Node2D) -> void:
	_player = player
	_build()


func is_departing() -> bool:
	return not _trip.is_empty()


## Starts the local countdown. Everyone online in town sees it.
func begin_departure(stage: Dictionary, danger: int, player_name: String) -> void:
	if is_departing():
		return
	_trip = {"scene": str(stage["scene"]), "id": str(stage["id"]), "danger": danger}
	_departures.show_countdown(PortalDepartures.LOCAL_ID, player_name, str(stage["title"]), DEPARTURE_SECONDS)
	NetworkManager.send_portal_countdown(_trip["id"])


func cancel_departure() -> void:
	if not is_departing():
		return
	_clear_trip()
	NetworkManager.send_portal_cancel()


func show_remote_departure(player_id: int, player_name: String, stage_id: String, seconds: float) -> void:
	var title := stage_id
	for stage in StageRegistry.all():
		if str(stage["id"]) == stage_id:
			title = str(stage["title"])
			break
	_departures.show_countdown(player_id, player_name, title, seconds)


func remove_remote_departure(player_id: int) -> void:
	_departures.remove(player_id)


func _process(_delta: float) -> void:
	if not is_departing() or not is_instance_valid(_player):
		return
	if _player.global_position.distance_to(global_position) > DEPARTURE_REACH:
		cancel_departure()
		walked_away.emit()
		return
	if _departures.seconds_left(PortalDepartures.LOCAL_ID) > 0.0:
		return
	var trip := _trip
	_clear_trip()
	departed.emit(trip["scene"], trip["id"], int(trip["danger"]))


func _clear_trip() -> void:
	_trip = {}
	_departures.remove(PortalDepartures.LOCAL_ID)


func _build() -> void:
	var swirl := Sprite2D.new()
	swirl.texture = PORTAL_TEXTURE
	swirl.scale = Vector2(1.5, 0.84)
	swirl.position = Vector2(0, -4)
	add_child(swirl)
	var glow := PointLight2D.new()
	glow.texture = PORTAL_TEXTURE
	glow.color = Color("#B48CF0")
	glow.energy = 0.6
	glow.texture_scale = 2.0
	add_child(glow)
	var spin := create_tween().set_loops()
	spin.tween_property(swirl, "rotation", TAU, 4.0).from(0.0)
	var pulse := create_tween().set_loops()
	pulse.tween_property(swirl, "modulate:a", 0.7, 0.9)
	pulse.tween_property(swirl, "modulate:a", 1.0, 0.9)
	add_child(TownSprites.name_tag("Portal", Color("#C8A0F0"), -58))
	_departures = PortalDepartures.new()
	_departures.name = "Departures"
	add_child(_departures)
