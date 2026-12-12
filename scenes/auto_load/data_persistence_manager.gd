extends Node
class_name DataPersistenceManager

# Sinais básicos
signal player_data_loaded
signal player_data_saved

# Dados do jogador (simples)
var player_data = {
    "player": {
        "meta_upgrade_currency": 0,
        "meta_upgrades": {},
        "current_class": "knight",
        "classes": {"knight": {"level": 1, "xp": 0}},
        "stats": {"xp": 0, "level": 1, "max_health": 100.0, "current_health": 100.0, "max_mana": 50.0, "current_mana": 50.0},
        "login": {"remember_me": false, "last_email": ""}
    }
}

func _ready():
    # Simplesmente emitir que carregou
    player_data_loaded.emit()

func save_player_data() -> void:
    # Versão simples - só salva no local temporário
    pass

func get_player_data() -> Dictionary:
    return player_data.copy()
