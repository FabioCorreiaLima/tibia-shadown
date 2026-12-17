extends Node
## Testes da Fase 1: Groups, GameData, StatsComponent, ManaComponent e GameEvents.

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(Groups.PLAYER == &"player", "Groups.PLAYER mudou de nome.")
	_check(Groups.first_player(self) == null, "Não deveria haver jogador na cena de teste.")

	var data := GameData.new().apply_dict({"id": "skeleton", "name": "Esqueleto", "version": 3})
	_check(data.id == &"skeleton", "GameData não leu o id.")
	_check(data.display_name == "Esqueleto", "GameData não leu o nome.")
	_check(data.version == 3, "GameData não leu a versão.")

	var stats := StatsComponent.new()
	stats.base_defense = 2.0
	add_child(stats)
	var buff := stats.add_modifier(1.5, 3.0, 2.0)
	_check(is_equal_approx(stats.damage_multiplier, 1.5), "Bônus de dano não aplicado.")
	_check(is_equal_approx(stats.defense, 5.0), "Bônus de defesa não aplicado.")
	_check(is_equal_approx(stats.movement_speed, 160.0), "Bônus de velocidade não aplicado.")
	stats.remove_modifier(buff)
	_check(is_equal_approx(stats.defense, 2.0), "Bônus não foi removido.")

	var mana := ManaComponent.new()
	mana.max_mana = 50.0
	add_child(mana)
	_check(is_equal_approx(mana.current_mana, 50.0), "Mana não começa cheia.")
	_check(mana.spend(20.0), "Não gastou mana disponível.")
	_check(not mana.spend(40.0), "Gastou mais mana do que tinha.")
	_check(is_equal_approx(mana.restore(100.0), 20.0), "Restaurou além do máximo.")

	var received := []
	GameEvents.enemy_died.connect(func(_enemy, enemy_data): received.append(enemy_data))
	var kills_before: int = GameEvents.stage_kills
	GameEvents.emit_enemy_killed()
	_check(GameEvents.stage_kills == kills_before + 1, "emit_enemy_killed não contou a morte.")
	_check(received.size() == 1, "enemy_died não foi emitido.")

	if not _failed:
		print("Base test passed.")
	get_tree().quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
