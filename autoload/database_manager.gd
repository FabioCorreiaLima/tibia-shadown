extends Node

signal database_loaded
signal vocation_data_loaded(vocation_id: String, data: Dictionary)
signal spell_data_loaded(spell_name: String, data: Dictionary)

var _database: Dictionary = {}
var _loaded: bool = false

const DATABASE_PATH = "res://data/database.json"

func _ready() -> void:
	load_database()

func load_database() -> void:
	var file = FileAccess.open(DATABASE_PATH, FileAccess.READ)
	if file == null:
		push_error("DatabaseManager: não foi possível abrir %s" % DATABASE_PATH)
		return
	var json_content = file.get_as_text()
	var result = JSON.parse_string(json_content)
	if result == null:
		push_error("DatabaseManager: falha ao parsear JSON do banco de dados.")
		return
	_database = result
	_loaded = true
	database_loaded.emit()

func get_database() -> Dictionary:
	return _database.duplicate()

func get_vocations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _loaded:
		return result
	for v in _database.get("vocations", []):
		if v is Dictionary:
			result.append(v)
	return result

func get_vocation(vocation_id: String) -> Dictionary:
	for v in get_vocations():
		if v.get("id") == vocation_id:
			return v.duplicate()
	return {}

func get_spells_for_vocation(vocation_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var spells_section = _database.get("spells", {})
	for s in spells_section.get(vocation_id, []):
		if s is Dictionary:
			result.append(s)
	return result

func get_spell(vocation_id: String, spell_name: String) -> Dictionary:
	for s in get_spells_for_vocation(vocation_id):
		if s.get("spell_name") == spell_name:
			return s.duplicate()
	return {}

func get_talents() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for t in _database.get("talents", []):
		if t is Dictionary:
			result.append(t)
	return result

func get_talent(talent_id: String) -> Dictionary:
	for t in get_talents():
		if t.get("id") == talent_id:
			return t.duplicate()
	return {}

func get_default_save() -> Dictionary:
	return _database.get("default_save", {}).duplicate()

func get_database_version() -> String:
	return _database.get("version", "1.0.0")

func is_loaded() -> bool:
	return _loaded

# Métodos para futura migração para banco real
# Estes métodos preparam a transição sem quebrar o SaveManager existente
func save_vocation_data(vocation_id: String, data: Dictionary) -> void:
	# Placeholder para futura persistência em banco real
	# Por enquanto só atualiza a memória
	if not _database.has("vocations"):
		_database["vocations"] = []
	var found = false
	for i in range(_database["vocations"].size()):
		if _database["vocations"][i].get("id") == vocation_id:
			_database["vocations"][i] = data
			found = true
			break
	if not found:
		_database["vocations"].append(data)
	vocation_data_loaded.emit(vocation_id, data)

func save_spell_data(vocation_id: String, spell_name: String, data: Dictionary) -> void:
	# Placeholder para futura persistência em banco real
	if not _database.has("spells"):
		_database["spells"] = {}
	if not _database["spells"].has(vocation_id):
		_database["spells"][vocation_id] = []
	var spells = _database["spells"][vocation_id]
	var found = false
	for i in range(spells.size()):
		if spells[i].get("spell_name") == spell_name:
			spells[i] = data
			found = true
			break
	if not found:
		spells.append(data)
	spell_data_loaded.emit(spell_name, data)
