class_name TownTalk
extends Node
## Who or what the player can talk to from where they stand, and what the talk
## button (or key) does with it.

const TALK_DISTANCE := 62.0
## The "kind" of `nearby`.
const NPC := "npc"
const PLAYER := "player"
const RAID_PORTAL := "raid_portal"

## {kind, id, name} of who is near; empty when nobody is.
var nearby: Dictionary = {}

var _hub: HubWorld


func setup(hub: HubWorld) -> void:
	_hub = hub


func _process(_delta: float) -> void:
	var found := _find_nearby()
	if found.hash() == nearby.hash():
		return
	nearby = found
	match str(nearby.get("kind", "")):
		PLAYER:
			_hub.hud.show_talk_button("Desafiar %s" % nearby["name"])
		NPC:
			_hub.hud.show_talk_button("Falar com %s" % nearby["name"])
		RAID_PORTAL:
			_hub.hud.show_talk_button("Enfrentar %s%s" % [nearby["name"], StaminaApi.price_tag(NetworkManager.raid.arena_price())])
		_:
			_hub.hud.hide_talk_button()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
		if not nearby.is_empty() and _hub.desk.is_clear():
			interact()
			get_viewport().set_input_as_handled()


func interact() -> void:
	match str(nearby.get("kind", "")):
		PLAYER:
			_hub.windows.duel_invites.challenge(int(nearby["id"]))
		NPC:
			_hub.open_npc(str(nearby["id"]))
		RAID_PORTAL:
			_hub.trips.enter_raid_arena()


## The portal of the invasion comes first, then the closest townsperson and,
## with none around, the closest character.
func _find_nearby() -> Dictionary:
	if ApiClient.idle.is_away():
		return {}
	var here := _hub.player.global_position
	var portal := _hub.raid.portal()
	if portal != null and here.distance_to(portal.global_position) < TALK_DISTANCE:
		return {"kind": RAID_PORTAL, "name": portal.boss_name}
	var npc := _hub.npcs.closest(here, TALK_DISTANCE)
	if not npc.is_empty():
		return {"kind": NPC, "id": str(npc["id"]), "name": str(npc["name"])}
	return _closest_player(here)


func _closest_player(here: Vector2) -> Dictionary:
	var found: Dictionary = {}
	var reach := TALK_DISTANCE
	for id: int in NetworkManager.room.players:
		var state: Dictionary = NetworkManager.room.players[id]
		var distance := here.distance_to(state.get("pos", Vector2.ZERO))
		if distance < reach:
			reach = distance
			found = {"kind": PLAYER, "id": id, "name": str(state.get("name", ""))}
	return found
