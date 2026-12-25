class_name TownTrips
extends Node
## The ways out of the town: through the portal to a stage, hunting offline,
## to a duel in the arena and to the boss of an invasion.

const ARENA := "res://world/duel_arena/duel_arena.tscn"
const RAID_ARENA := "res://world/raid_arena/raid_arena.tscn"

## On the way out: nothing else can start.
var leaving := false

var _hub: HubWorld
var _portal: TownPortal


func setup(hub: HubWorld, portal: TownPortal) -> void:
	_hub = hub
	_portal = portal
	_portal.entered.connect(_enter_stage)
	_portal.found_asleep.connect(_hub.toast.bind("O portal está fechado. Escolha a fase com o Guarda Rui, ao lado."))
	NetworkManager.arena.started.connect(_enter_duel_arena)


## The guard opens the portal to this stage; the trip starts when the player
## walks into it.
func choose_stage(stage: Dictionary, danger: int = 0, offline: bool = false) -> void:
	if leaving or not _can_leave():
		return
	_portal.open(stage, danger, offline)
	_hub.notice("Portal aberto para %s. Entre nele para %s." % [str(stage["title"]), "caçar offline" if offline else "partir"])


func is_portal_open() -> bool:
	return _portal.is_open()


## Through the red portal, to the boss of the invasion.
func enter_raid_arena() -> void:
	if leaving:
		return
	_start()
	var reply: Dictionary = await NetworkManager.raid.enter_arena()
	if not bool(reply.get("ok", false)):
		_stay(str(reply.get("message", "")))
		return
	PortalEffects.teleport(_hub, RaidPortal.THEME, _hub.player.position)
	ScreenTransition.transition_to_scene(RAID_ARENA)


func _enter_stage(trip: Dictionary) -> void:
	if leaving:
		return
	if not _can_leave():
		_portal.turn_back()
		return
	_start()
	await get_tree().create_timer(TownPortal.WALK_IN_SECONDS).timeout
	if bool(trip["offline"]):
		await _hub.idle_training.leave(trip["id"])
		_stay()
		_portal.turn_back()
		return
	# The server checks the level and starts the clock for this run.
	var reply: Dictionary = await NetworkManager.stage.enter(trip["id"], int(trip["danger"]))
	if not bool(reply.get("ok", false)):
		_stay(str(reply.get("message", "Não foi possível entrar na fase.")))
		_portal.turn_back()
		return
	ApiClient.danger.current = int(trip["danger"])
	ScreenTransition.transition_to_scene(trip["scene"])


## The server put this character in a live fight.
func _enter_duel_arena() -> void:
	leaving = true
	ScreenTransition.transition_to_scene(ARENA)


func _start() -> void:
	leaving = true
	_hub.player.input.enabled = false


## The trip did not happen; `why` is what the player reads.
func _stay(why: String = "") -> void:
	leaving = false
	_hub.player.input.enabled = true
	if not why.is_empty():
		_hub.toast(why)


## Says why when the player can't leave town now.
func _can_leave() -> bool:
	var problem := ""
	if ApiClient.idle.is_away():
		problem = ErrorText.of("TRAINING_ACTIVE")
	elif not NetworkManager.is_online():
		problem = NetworkManager.OFFLINE_TEXT
	elif not ApiClient.stamina.has_enough(StaminaApi.STAGE):
		problem = ErrorText.of("NOT_ENOUGH_STAMINA")
	if not problem.is_empty():
		_hub.toast(problem)
	return problem.is_empty()
