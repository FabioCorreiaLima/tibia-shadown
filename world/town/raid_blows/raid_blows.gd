class_name RaidBlows
extends Node2D
## The blows of the other players in the invasion, in the square and against the
## boss: each one's basic attack flies to what the server says they hit. Only for
## show: the life drops with what the server sends.

const CHEST := Vector2(0, -12)
## How far from the player the arc of a sword is drawn.
const SWING_REACH := 18.0
const SWING := "swing"

var _others: RemotePlayers
var _target_of: Callable


## `target_of` takes the id of a monster and gives its RaidInvader, or null.
func setup(others: RemotePlayers, target_of: Callable) -> void:
	_others = others
	_target_of = target_of
	z_index = 30
	NetworkManager.raid_blows_seen.connect(_on_blows)


## `blows` is what ServerMessages.raid_blows gives.
func _on_blows(blows: Array[Dictionary]) -> void:
	for blow in blows:
		var figure := _others.figure(blow["by"])
		var target: RaidInvader = _target_of.call(blow["on"])
		if figure != null and target != null:
			_strike(figure, str(NetworkManager.remote_players[blow["by"]]["vocation"]), target)


func _strike(figure: RemoteCharacter, vocation: String, target: RaidInvader) -> void:
	var art := ArenaSpells.art(vocation, ArenaSpells.ATTACK)
	var look: Dictionary = art["look"]
	var from := figure.global_position + CHEST
	figure.play_attack(target.global_position)
	CombatSfx.play(self, art["sound"], from, CombatSfx.ENEMY_OFFSET_DB)
	if look.has("projectile"):
		var shot := RaidShot.new()
		add_child(shot)
		shot.setup(from, target, art)
		return
	var goal := target.global_position + target.any_hit_point()
	var facing := from.direction_to(goal)
	SpellVisuals.play(self, look, SWING, from + facing * SWING_REACH, facing.angle())
	RaidShot.land(self, goal, art)
