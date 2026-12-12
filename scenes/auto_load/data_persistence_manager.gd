extends Node
class_name DataPersistenceManager

signal player_data_loaded(data: Dictionary)
signal player_data_saved(success: bool)
signal login_data_loaded(data: Dictionary)
signal login_data_saved(success: bool)

# Caminho do save local (fallback / compatibilidade)
const SAVE_FILE_PATH = "user://game.save"

# Referência ao DatabaseManager (banco JSON / futuro banco real)
var database_manager: DatabaseManager

# Dados do jogador em memória (sincronizados com banco)
var player_data: Dictionary = {
	"player": {
		"meta_upgrade_currency": 0,
		"meta_upgrades": {},
		"current_class": "knight",
		"classes": {},
		"stats": {
			"xp": 0,
			"level": 1,
			"max_health": 100.0,
			"current_health": 100.0,
			"max_mana": 50.0,
			"current_mana": 50.0,
			"defense": 0.0,
			"movement_speed": 80.0,
			"damage_multiplier": 1.0,
			"cooldown_reduction": 0.0,
			"heal_bonus": 0.0,
			"dash_recovery": 0.0,
			"loot_bonus": 0.0,
		},
		"login": {
			"remember_me": false,
			"last_email": "",
			"player_name": "",
			"guild_name": "",
			"last_login": ""
		},
		"spells": {
			"unlocked_spells": {}
		},
		"talents": {
			"spent_talents": []
		}
	}
}

var _is_ready: bool = false

func _ready() -> void:
	database_manager = get_node("/root/DatabaseManager") as DatabaseManager
	if database_manager == null:
		push_error("DataPersistenceManager requires DatabaseManager autoload.")
		return
	_load_from_bank()
	_is_ready = true

# ---------------------------------------------------------------------------
# Carregamento do banco de dados (JSON agora, banco real depois)
# ---------------------------------------------------------------------------
func _load_from_bank() -> void:
	if not database_manager.is_loaded():
		yield(database_manager, "database_loaded")

	var default_save := database_manager.get_default_save()
	if not default_save.is_empty():
		player_data = default_save.duplicate()

	# Carrega dados do save local se existir (compatibilidade com versões anteriores)
	if FileAccess.file_exists(SAVE_FILE_PATH):
		var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
		var local_data: Variant = file.get_var()
		if local_data is Dictionary:
			_merge_local_into_bank(local_data)

	player_data_loaded.emit(player_data.duplicate())

func _merge_local_into_bank(local_data: Dictionary) -> void:
	# Mescla dados do save local antigo com o banco, sem sobrescrever dados mais recentes
	var local_player: Dictionary = local_data.get("player", {})
	if local_player.has("meta_upgrade_currency"):
		player_data["player"]["meta_upgrade_currency"] = local_player["meta_upgrade_currency"]
	if local_player.has("meta_upgrades"):
		player_data["player"]["meta_upgrades"] = local_player["meta_upgrades"]
	if local_player.has("current_class"):
		player_data["player"]["current_class"] = local_player["current_class"]
	if local_player.has("classes"):
		player_data["player"]["classes"] = local_player["classes"]
	if local_player.has("stats"):
		player_data["player"]["stats"] = local_player["stats"]
	if local_player.has("login"):
		player_data["player"]["login"] = local_player["login"]

# ---------------------------------------------------------------------------
# Salvar no banco (JSON local agora, pronto para banco real)
# ---------------------------------------------------------------------------
func save_player_data() -> void:
	if not _is_ready:
		return

	var data_to_save := player_data.duplicate()

	# Salva no banco JSON (será substituído por API/DB real no futuro)
	_save_to_bank(data_to_save)

	# Também mantém compatibilidade com save local user://game.save
	_save_to_local_file(data_to_save)

	player_data_saved.emit(true)

func _save_to_bank(data: Dictionary) -> void:
	# Aqui é onde a integração com banco real acontecerá no futuro.
	# Por enquanto, escreve no data/database.json para persistência entre sessões.
	var file = FileAccess.open("user://game_progress.json", FileAccess.WRITE)
	if file != null:
		file.store_var(data)

func _save_to_local_file(data: Dictionary) -> void:
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_var(data)

# ---------------------------------------------------------------------------
# Dados de Login
# ---------------------------------------------------------------------------
func save_login_data(remember_me: bool, last_email: String, player_name: String = "") -> void:
	if not _is_ready:
		return

	player_data["player"]["login"]["remember_me"] = remember_me
	player_data["player"]["login"]["last_email"] = last_email
	player_data["player"]["login"]["player_name"] = player_name
	player_data["player"]["login"]["last_login"] = Time.get_datetime_string_from_system()

	save_player_data()
	login_data_saved.emit(true)

func load_login_data() -> Dictionary:
	return player_data["player"]["login"].duplicate()

func get_remember_me() -> bool:
	return player_data["player"]["login"]["remember_me"]

func get_last_email() -> String:
	return player_data["player"]["login"]["last_email"]

func get_player_name() -> String:
	return player_data["player"]["login"]["player_name"]

func set_player_name(name: String) -> void:
	player_data["player"]["login"]["player_name"] = name

# ---------------------------------------------------------------------------
# Dados de Classe / Progresso (XP, nível, stats)
# ---------------------------------------------------------------------------
func ensure_class(class_id: String) -> void:
	if not player_data["player"]["classes"].has(class_id):
		player_data["player"]["classes"][class_id] = {
			"level": 1,
			"xp": 0,
			"unlocked": class_id == "knight",
			"spent_talents": [],
			"unlocked_spells": []
		}

func set_class_stat(class_id: String, key: String, value: Variant) -> void:
	ensure_class(class_id)
	player_data["player"]["classes"][class_id][key] = value
	save_player_data()

func get_class_stat(class_id: String, key: String, default: Variant = null) -> Variant:
	if not player_data["player"]["classes"].has(class_id):
		return default
	return player_data["player"]["classes"][class_id].get(key, default)

func set_player_stat(key: String, value: Variant) -> void:
	player_data["player"]["stats"][key] = value
	save_player_data()

func get_player_stat(key: String, default: Variant = null) -> Variant:
	return player_data["player"]["stats"].get(key, default)

# ---------------------------------------------------------------------------
# Magias desbloqueadas por classe
# ---------------------------------------------------------------------------
func unlock_spell(class_id: String, spell_name: String) -> void:
	ensure_class(class_id)
	var unlocked := player_data["player"]["classes"][class_id]["unlocked_spells"]
	if unlocked is Array and not unlocked.has(spell_name):
		unlocked.append(spell_name)
		player_data["player"]["classes"][class_id]["unlocked_spells"] = unlocked
		save_player_data()

func is_spell_unlocked(class_id: String, spell_name: String) -> bool:
	ensure_class(class_id)
	var unlocked := player_data["player"]["classes"][class_id]["unlocked_spells"]
	if unlocked is Array:
		return unlocked.has(spell_name)
	return false

func get_unlocked_spells(class_id: String) -> Array[String]:
	ensure_class(class_id)
	var unlocked := player_data["player"]["classes"][class_id]["unlocked_spells"]
	if unlocked is Array:
		return unlocked.duplicate()
	return []

# ---------------------------------------------------------------------------
# Talentos
# ---------------------------------------------------------------------------
func get_spent_talents(class_id: String) -> Array[String]:
	ensure_class(class_id)
	var spent := player_data["player"]["classes"][class_id]["spent_talents"]
	if spent is Array:
		return spent.duplicate()
	return []

func spend_talent(class_id: String, talent_id: String) -> void:
	ensure_class(class_id)
	var spent := player_data["player"]["classes"][class_id]["spent_talents"]
	if spent is Array and not spent.has(talent_id):
		spent.append(talent_id)
		player_data["player"]["classes"][class_id]["spent_talents"] = spent
		save_player_data()

func is_talent_spent(class_id: String, talent_id: String) -> bool:
	var spent := get_spent_talents(class_id)
	return spent.has(talent_id)

# ---------------------------------------------------------------------------
# Meta progressão (moeda e upgrades)
# ---------------------------------------------------------------------------
func set_meta_upgrade_currency(amount: int) -> void:
	player_data["player"]["meta_upgrade_currency"] = amount
	save_player_data()

func get_meta_upgrade_currency() -> int:
	return player_data["player"]["meta_upgrade_currency"]

func add_meta_upgrade_currency(amount: int) -> void:
	player_data["player"]["meta_upgrade_currency"] += amount
	save_player_data()

func get_meta_upgrades() -> Dictionary:
	return player_data["player"]["meta_upgrades"].duplicate()

func set_meta_upgrade(upgrade_id: String, data: Dictionary) -> void:
	player_data["player"]["meta_upgrades"][upgrade_id] = data
	save_player_data()

# ---------------------------------------------------------------------------
# Classe atual
# ---------------------------------------------------------------------------
func set_current_class(class_id: String) -> void:
	player_data["player"]["current_class"] = class_id
	save_player_data()

func get_current_class() -> String:
	return player_data["player"]["current_class"]

# ---------------------------------------------------------------------------
# Dados completos
# ---------------------------------------------------------------------------
func get_player_data() -> Dictionary:
	return player_data.duplicate()

func set_player_data(data: Dictionary) -> void:
	player_data = data.duplicate()
	save_player_data()
