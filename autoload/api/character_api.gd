class_name CharacterApi
extends ApiPart
## The active character's save and level.

const DEBOUNCE_SECONDS := 2.0
## Wait before sending again a save the server did not take.
const RETRY_SECONDS := 15.0

## The server's save is already loaded, so changes made here may be sent.
var save_synced := false
var _save_timer := Timer.new()


func _init(api: Node) -> void:
	super(api)
	_save_timer.one_shot = true
	_save_timer.timeout.connect(push_save)
	api.add_child(_save_timer, false, Node.INTERNAL_MODE_BACK)


func forget() -> void:
	save_synced = false


## Sends now a save that was waiting, while its character is still the active one.
func flush_save() -> void:
	if not _save_timer.is_stopped():
		_save_timer.stop()
		push_save()


## Sends a while after the first change, so steady changes still get through.
func save_later() -> void:
	if save_synced:
		_send_in(DEBOUNCE_SECONDS)


func _send_in(seconds: float) -> void:
	if _api.has_active_player() and _save_timer.is_stopped():
		_save_timer.start(seconds)


func list_all() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/players")
	if answered(result):
		_api.unlocks.apply(result.data.get("unlocks"))
	return result


## Loads the server save into the game, or uploads the local one if the
## server has none yet.
func sync(class_id: String = "") -> Dictionary:
	var remote: Dictionary = await _api.player_request("GET", "/state", null, "Nenhum personagem conectado.")
	if not remote.ok:
		return remote
	if not remote.data is Dictionary:
		return _api.fail(0, ErrorText.GENERIC)
	save_synced = true
	var has_save: bool = remote.data.get("state") is Dictionary \
		and not (remote.data.get("state") as Dictionary).is_empty()
	if not has_save:
		# A new character starts from a fresh save, never from whatever
		# another account or character left on this device.
		SaveManager.replace_player_data({})
		_prepare_class(class_id)
		return await push_save()
	SaveManager.replace_player_data(remote.data.state)
	_prepare_class(class_id)
	return remote


func _prepare_class(class_id: String) -> void:
	if class_id.is_empty():
		return
	SaveManager.ensure_class(class_id)
	SaveManager.set_class_stat(class_id, "unlocked", true)
	SaveManager.set_current_class(class_id)
	_adopt_server_level(class_id)


## The server is what grows a character's level: the game always shows the server's.
func apply_level(level: int, experience: int) -> void:
	if not _api.has_active_player() or level < 1:
		return
	_api.active_player["level"] = level
	_api.active_player["experience"] = max(experience, 0)
	_adopt_server_level(SaveManager.get_current_class())


## The {level, experience} an answer brought, if it brought any.
func take_experience(raw: Variant) -> void:
	if raw is Dictionary:
		apply_level(int(raw.get("level", 1)), int(raw.get("experience", 0)))


func _adopt_server_level(class_id: String) -> void:
	if class_id.is_empty() or not _api.has_active_player():
		return
	var server_level := int(_api.active_player.get("level", 1))
	var server_xp := int(_api.active_player.get("experience", 0))
	SaveManager.set_class_stat(class_id, "level", server_level)
	SaveManager.set_class_stat(class_id, "xp", server_xp)
	SaveManager.set_player_stat("level", server_level)
	SaveManager.set_player_stat("xp", server_xp)


## Sends the save now instead of waiting for the pause after the last change.
func push_save() -> Dictionary:
	if not save_synced:
		return _api.fail(0, "O save do servidor ainda não carregou.")
	var state := SaveManager.get_player_data()
	# The e-mail and "remember me" belong to this device.
	(state["player"] as Dictionary).erase("login")
	var body := {"state": state}
	var result: Dictionary = await _api.player_request("PUT", "/state", body)
	if not result.ok and result.code != _api.OTHER_CHARACTER:
		_api.sync_failed.emit(result.error)
		if result.status == 0 or result.status >= 500:
			_send_in(RETRY_SECONDS)
	return result
