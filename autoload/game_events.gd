extends Node

signal experience_vial_collected(number)
signal ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary)
signal player_damaged
signal enemy_killed
## The player of the current scene is ready. Listen to this instead of
## looking the player up by group every frame.
signal player_spawned(player: Node2D)
## The player lost all life and the stage is over.
signal player_died
## A hunting stage started or was cleared (scene path of the stage).
signal stage_started(stage_scene: String)
signal stage_cleared(stage_scene: String)

## Monsters killed in the current stage; the stage resets it when it starts.
var stage_kills := 0

func emit_experience_vial_collected(number: float) -> void:
	experience_vial_collected.emit(number)

func emit_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	ability_upgrade_added.emit(upgrade, current_upgrades)

func emit_player_damaged():
	player_damaged.emit()

func emit_enemy_killed() -> void:
	stage_kills += 1
	enemy_killed.emit()

func emit_player_spawned(player: Node2D) -> void:
	player_spawned.emit(player)

func emit_player_died() -> void:
	player_died.emit()

func emit_stage_started(stage_scene: String) -> void:
	stage_kills = 0
	stage_started.emit(stage_scene)

func emit_stage_cleared(stage_scene: String) -> void:
	stage_cleared.emit(stage_scene)
