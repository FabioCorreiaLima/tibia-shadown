extends Node

# SaveManager mantido para compatibilidade com código existente.
# Todos os métodos agora delegam para DataPersistenceManager (banco de dados).
# Se o DataPersistenceManager não estiver pronto, usa save_data local como fallback.

var _data_persistence: Node

var save_data: Dictionary = {
	'player': {
		'meta_upgrade_currency': 0,
		'meta_upgrades': {},
		'current_class': 'no_class',
		'classes': {},
		'stats': {
			'xp': 0,
			'level': 1,
			'max_health': 100.0,
			'current_health': 100.0,
			'max_mana': 50.0,
			'current_mana': 50.0,
			'defense': 0.0,
			'movement_speed': 80.0,
		},
		'login': {
			'remember_me': false,
			'last_email': '',
		}
	}
}

func _ready() -> void:
	_data_persistence = get_node_or_null("/root/DataPersistenceManager")
	if _data_persistence != null:
		_data_persistence.player_data_loaded.connect(_on_player_data_loaded)

func _on_player_data_loaded(data: Dictionary) -> void:
	save_data = data.duplicate()

func save() -> void:
	if _data_persistence != null:
		_data_persistence.save_player_data()
	else:
		_fallback_save_local()

func _fallback_save_local() -> void:
	const SAVE_FILE_PATH = 'user://game.save'
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_var(save_data)

func ensure_class(class_id: String) -> void:
	if _data_persistence != null:
		_data_persistence.ensure_class(class_id)
	else:
		if not save_data['player']['classes'].has(class_id):
			save_data['player']['classes'][class_id] = {
				'level': 1,
				'xp': 0,
				'unlocked': class_id == 'knight'
			}
		save()

func set_class_stat(class_id: String, key: String, value: Variant) -> void:
	if _data_persistence != null:
		_data_persistence.set_class_stat(class_id, key, value)
	else:
		ensure_class(class_id)
		save_data['player']['classes'][class_id][key] = value
		save()

func get_class_stat(class_id: String, key: String, default: Variant = null) -> Variant:
	if _data_persistence != null:
		return _data_persistence.get_class_stat(class_id, key, default)
	if not save_data['player']['classes'].has(class_id):
		return default
	return save_data['player']['classes'][class_id].get(key, default)

func set_player_stat(key: String, value: Variant) -> void:
	if _data_persistence != null:
		_data_persistence.set_player_stat(key, value)
	else:
		save_data['player']['stats'][key] = value
		save()

func get_player_stat(key: String, default: Variant = null) -> Variant:
	if _data_persistence != null:
		return _data_persistence.get_player_stat(key, default)
	return save_data['player']['stats'].get(key, default)

func set_remember_me(value: bool) -> void:
	if _data_persistence != null:
		_data_persistence.save_login_data(value, get_last_email(), get_player_name())
	else:
		save_data['player']['login']['remember_me'] = value
		save()

func get_remember_me() -> bool:
	if _data_persistence != null:
		return _data_persistence.get_remember_me()
	return save_data['player']['login']['remember_me']

func set_last_email(email: String) -> void:
	if _data_persistence != null:
		_data_persistence.save_login_data(get_remember_me(), email, get_player_name())
	else:
		save_data['player']['login']['last_email'] = email
		save()

func get_last_email() -> String:
	if _data_persistence != null:
		return _data_persistence.get_last_email()
	return save_data['player']['login']['last_email']

func set_player_name(name: String) -> void:
	if _data_persistence != null:
		_data_persistence.set_player_name(name)
	else:
		save_data['player']['login']['player_name'] = name
		save()

func get_player_name() -> String:
	if _data_persistence != null:
		return _data_persistence.get_player_name()
	return save_data['player']['login'].get('player_name', '')

# Novos métodos para magias e talentos (banco de dados)
func unlock_spell(class_id: String, spell_name: String) -> void:
	if _data_persistence != null:
		_data_persistence.unlock_spell(class_id, spell_name)
	else:
		ensure_class(class_id)
	var unlocked: Array = save_data['player']['classes'][class_id].get('unlocked_spells', [])
	if not unlocked.has(spell_name):
		unlocked.append(spell_name)
		save_data['player']['classes'][class_id]['unlocked_spells'] = unlocked
		save()

func is_spell_unlocked(class_id: String, spell_name: String) -> bool:
	if _data_persistence != null:
		return _data_persistence.is_spell_unlocked(class_id, spell_name)
	var unlocked: Array = save_data['player']['classes'].get(class_id, {}).get('unlocked_spells', [])
	if unlocked is Array:
		return unlocked.has(spell_name)
	return false

func get_unlocked_spells(class_id: String) -> Array:
	if _data_persistence != null:
		return _data_persistence.get_unlocked_spells(class_id)
	var unlocked: Array = save_data['player']['classes'].get(class_id, {}).get('unlocked_spells', [])
	if unlocked is Array:
		return unlocked.duplicate()
	return []

func spend_talent(class_id: String, talent_id: String) -> void:
	if _data_persistence != null:
		_data_persistence.spend_talent(class_id, talent_id)
	else:
		ensure_class(class_id)
		var spent: Array = save_data['player']['classes'][class_id].get('spent_talents', [])
		if not spent.has(talent_id):
			spent.append(talent_id)
			save_data['player']['classes'][class_id]['spent_talents'] = spent
			save()

func is_talent_spent(class_id: String, talent_id: String) -> bool:
	if _data_persistence != null:
		return _data_persistence.is_talent_spent(class_id, talent_id)
	var spent: Array = save_data['player']['classes'].get(class_id, {}).get('spent_talents', [])
	if spent is Array:
		return spent.has(talent_id)
	return false

func get_spent_talents(class_id: String) -> Array:
	if _data_persistence != null:
		return _data_persistence.get_spent_talents(class_id)
	var spent: Array = save_data['player']['classes'].get(class_id, {}).get('spent_talents', [])
	if spent is Array:
		return spent.duplicate()
	return []

func set_meta_upgrade_currency(amount: int) -> void:
	if _data_persistence != null:
		_data_persistence.set_meta_upgrade_currency(amount)
	else:
		save_data['player']['meta_upgrade_currency'] = amount
		save()

func get_meta_upgrade_currency() -> int:
	if _data_persistence != null:
		return _data_persistence.get_meta_upgrade_currency()
	return save_data['player']['meta_upgrade_currency']

func add_meta_upgrade_currency(amount: int) -> void:
	if _data_persistence != null:
		_data_persistence.add_meta_upgrade_currency(amount)
	else:
		save_data['player']['meta_upgrade_currency'] += amount
		save()

func get_meta_upgrades() -> Dictionary:
	if _data_persistence != null:
		return _data_persistence.get_meta_upgrades()
	return save_data['player']['meta_upgrades'].duplicate()

func set_meta_upgrade(upgrade_id: String, data: Dictionary) -> void:
	if _data_persistence != null:
		_data_persistence.set_meta_upgrade(upgrade_id, data)
	else:
		save_data['player']['meta_upgrades'][upgrade_id] = data
		save()

func set_current_class(class_id: String) -> void:
	if _data_persistence != null:
		_data_persistence.set_current_class(class_id)
	else:
		save_data['player']['current_class'] = class_id
		save()

func get_current_class() -> String:
	if _data_persistence != null:
		return _data_persistence.get_current_class()
	return save_data['player']['current_class']

func get_inventory() -> Dictionary:
	if _data_persistence != null:
		return _data_persistence.get_inventory()
	var inventory: Variant = save_data['player'].get('inventory', {})
	return inventory.duplicate(true) if inventory is Dictionary else {}

func set_inventory(data: Dictionary) -> void:
	if _data_persistence != null:
		_data_persistence.set_inventory(data)
	else:
		save_data['player']['inventory'] = data.duplicate(true)
		save()
