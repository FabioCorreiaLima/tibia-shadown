extends Node
## Barramento de eventos do jogo. Quem emite não precisa saber quem escuta.
## Os quatro sinais antigos continuam iguais; os novos ainda não têm quem emita
## em todo lugar (isso entra nas próximas fases).

# --- Sinais antigos (mantidos) ---
signal experience_vial_collected(number: float)
signal ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary)
signal player_damaged
signal enemy_killed

# --- Sinais novos (Fase 1) ---
signal player_spawned(player: Node2D)
signal player_died(player: Node2D)
signal enemy_died(enemy: Node2D, enemy_data: Resource)
signal boss_phase_changed(boss: Node2D, phase_index: int)
signal stage_started(stage_id: StringName)
signal stage_cleared(stage_id: StringName)
signal level_up(new_level: int)
signal gems_changed(total: int)
signal inventory_changed
signal content_updated(version: int)
signal session_expired

## Monsters killed in the current stage; the stage resets it when it starts.
var stage_kills := 0


func emit_experience_vial_collected(number: float) -> void:
	experience_vial_collected.emit(number)


func emit_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	ability_upgrade_added.emit(upgrade, current_upgrades)


func emit_player_damaged() -> void:
	player_damaged.emit()


## enemy e enemy_data são opcionais para não quebrar quem já chama sem argumentos.
func emit_enemy_killed(enemy: Node2D = null, enemy_data: Resource = null) -> void:
	stage_kills += 1
	enemy_killed.emit()
	enemy_died.emit(enemy, enemy_data)


func emit_player_spawned(player: Node2D) -> void:
	player_spawned.emit(player)


func emit_player_died(player: Node2D = null) -> void:
	player_died.emit(player)


## Zera as mortes da fase e avisa que ela começou.
func emit_stage_started(stage_id: StringName) -> void:
	stage_kills = 0
	stage_started.emit(stage_id)


func emit_stage_cleared(stage_id: StringName) -> void:
	stage_cleared.emit(stage_id)
