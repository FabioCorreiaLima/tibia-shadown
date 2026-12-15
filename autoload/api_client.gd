extends Node
## Talks to the tibia-back-end API.  Every call returns a Dictionary:
## { "ok": bool, "status": int, "data": Variant, "error": String }.
## status 0 means the server could not be reached.  The game plays only
## through the server: the account, the characters and the save all live
## in the remote database, and the local save is just a copy of it.

signal logged_in(user: Dictionary)
signal logged_out
signal sync_failed(message: String)

const CONFIG_PATH := "user://api.cfg"
const DEFAULT_BASE_URL := "https://tibia-back-end.onrender.com"
const TIMEOUT_SECONDS := 8.0
const SAVE_DEBOUNCE_SECONDS := 2.0

## Vocation name on the server for each class id in the game.
const CLASS_TO_VOCATION := {
	"knight": "Knight",
	"soldier": "Knight",
	"paladin": "Paladin",
	"sorcerer": "Sorcerer",
	"druid": "Druid",
}

var base_url := DEFAULT_BASE_URL
var token := ""
var user: Dictionary = {}
var active_player: Dictionary = {}
## True when the last call could not reach the server.
var offline := false

var _save_timer: Timer
var _vocations_by_name: Dictionary = {}
var _run: Dictionary = {}


func _ready() -> void:
	_load_config()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SECONDS
	_save_timer.timeout.connect(_push_state_now)
	add_child(_save_timer)
	if DataPersistenceManager != null:
		DataPersistenceManager.player_data_saved.connect(_on_local_save)


func is_logged_in() -> bool:
	return not token.is_empty()


func has_active_player() -> bool:
	return is_logged_in() and active_player.has("id")


# --- Account ---------------------------------------------------------------

func login(email: String, password: String) -> Dictionary:
	var result := await request("POST", "/auth/login", {"email": email, "password": password}, false)
	_apply_session(result)
	return result


## Creates the account and its first character in one step.  Nothing is
## saved on the server if any part fails (for example a taken name).
func register(email: String, password: String, character_name: String, class_id: String = "knight", server_id: int = 0) -> Dictionary:
	var character := {
		"name": character_name.strip_edges(),
		"vocation": str(CLASS_TO_VOCATION.get(class_id, class_id.capitalize())),
	}
	if server_id > 0:
		character["serverId"] = server_id
	var body := {"email": email.strip_edges(), "password": password, "character": character}
	var result := await request("POST", "/auth/register", body, false)
	_apply_session(result)
	if result.ok and result.data is Dictionary and result.data.get("player") is Dictionary:
		active_player = result.data.player
	return result


## Worlds the player can pick when creating a character.
func list_servers() -> Dictionary:
	return await request("GET", "/servers", null, false)


## Creates another character on the logged-in account.
func create_player(character_name: String, class_id: String, server_id: int = 0) -> Dictionary:
	var vocation_id := await _vocation_id_for(class_id)
	if vocation_id <= 0:
		return _fail(404, "Essa vocação não existe no servidor.")
	var body := {"name": character_name.strip_edges(), "vocationId": vocation_id}
	if server_id > 0:
		body["serverId"] = server_id
	return await request("POST", "/players", body)


## The game class for a character from the server, by its vocation.
func class_for_player(player: Dictionary) -> String:
	await _vocation_id_for("knight")
	var raw: Variant = player.get("vocationId")
	var vocation_id := int(raw) if raw is int or raw is float else 0
	for class_id in ["knight", "paladin", "sorcerer", "druid"]:
		if int(_vocations_by_name.get(str(CLASS_TO_VOCATION[class_id]).to_lower(), -1)) == vocation_id:
			return class_id
	return "knight"


func select_player(player: Dictionary) -> void:
	active_player = player


func logout() -> void:
	token = ""
	user = {}
	active_player = {}
	logged_out.emit()


# --- Characters -------------------------------------------------------------

func list_players() -> Dictionary:
	return await request("GET", "/players")


## Finds this account's character for the chosen class, or creates one.
func ensure_player_for_class(class_id: String, preferred_name: String) -> Dictionary:
	var vocation_id := await _vocation_id_for(class_id)
	if vocation_id <= 0:
		return _fail(422, "Vocação não encontrada no servidor.")
	var listed := await list_players()
	if not listed.ok:
		return listed
	for p in listed.data.get("items", []):
		if int(p.get("vocationId", -1)) == vocation_id:
			active_player = p
			return {"ok": true, "status": 200, "data": p, "error": ""}
	var vocation_title := str(CLASS_TO_VOCATION.get(class_id, class_id.capitalize()))
	var names := [_clean_name(preferred_name), "%s %s" % [_clean_name(preferred_name), vocation_title]]
	var created := {}
	for candidate in names:
		created = await request("POST", "/players", {"name": candidate, "vocationId": vocation_id})
		if created.ok or created.status != 409:
			break
	if created.ok:
		active_player = created.data
	return created


## Loads the server save into the game, or uploads the local one if the
## server has none yet.
func sync_active_player(class_id: String = "") -> Dictionary:
	if not has_active_player():
		return _fail(0, "Nenhum personagem conectado.")
	var path := "/players/%d/state" % int(active_player.id)
	var remote := await request("GET", path)
	if not remote.ok:
		return remote
	if remote.status == 204 or not (remote.data is Dictionary) or not remote.data.has("state"):
		# A new character starts from a fresh save, never from whatever
		# another account or character left on this device.
		DataPersistenceManager.replace_player_data({}, false)
		_prepare_class(class_id)
		return await _push_state_now()
	var state: Variant = remote.data.state
	if state is Dictionary and not state.is_empty():
		DataPersistenceManager.replace_player_data(state, false)
	else:
		DataPersistenceManager.replace_player_data({}, false)
	_prepare_class(class_id)
	return remote


func _prepare_class(class_id: String) -> void:
	if class_id.is_empty():
		return
	DataPersistenceManager.ensure_class(class_id)
	DataPersistenceManager.set_class_stat(class_id, "unlocked", true)
	DataPersistenceManager.set_current_class(class_id)


## Asks the server to start timing a stage run. The server keeps the clock,
## so a run only counts if it was started here first.
func start_stage_run(stage_id: String) -> Dictionary:
	_run = {}
	if not has_active_player() or stage_id.is_empty():
		return _fail(0, "Offline")
	var path := "/players/%d/stages/%s/start" % [int(active_player.id), stage_id]
	var result := await request("POST", path)
	if result.ok:
		_run = {"stage_id": stage_id, "run_id": str(result.data.runId)}
	return result


## Starts a run for the stage whose scene is open, if it is one.
func start_stage_run_for_scene(scene_path: String) -> void:
	for stage in StageRegistry.all():
		if str(stage.get("scene", "")) == scene_path:
			await start_stage_run(str(stage.get("id", "")))
			return


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared and the kills.
func report_stage_run(stage_id: String, cleared: bool, kills: int = 0) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	if _run.is_empty() or str(_run.get("stage_id", "")) != stage_id:
		return _fail(0, "Esta partida não foi iniciada no servidor")
	var body := {"runId": _run.run_id, "cleared": cleared, "kills": max(kills, 0)}
	_run = {}
	return await request("POST", "/players/%d/stages/%s/runs" % [int(active_player.id), stage_id], body)


# --- Low level --------------------------------------------------------------

func request(method: String, path: String, body: Variant = null, with_auth: bool = true) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	add_child(http)
	var headers := PackedStringArray(["Accept: application/json"])
	var payload := ""
	if body != null:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	if with_auth and is_logged_in():
		headers.append("Authorization: Bearer %s" % token)
	var methods := {
		"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST, "PUT": HTTPClient.METHOD_PUT,
		"PATCH": HTTPClient.METHOD_PATCH, "DELETE": HTTPClient.METHOD_DELETE,
	}
	var err := http.request(base_url.trim_suffix("/") + path, headers, methods.get(method, HTTPClient.METHOD_GET), payload)
	if err != OK:
		http.queue_free()
		offline = true
		return _fail(0, "Não foi possível conectar ao servidor.")
	var response: Array = await http.request_completed
	http.queue_free()
	var result_code: int = response[0]
	var status: int = response[1]
	var raw: PackedByteArray = response[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		offline = true
		return _fail(0, "Servidor fora do ar.")
	offline = false
	var data: Variant = null
	if raw.size() > 0:
		data = JSON.parse_string(raw.get_string_from_utf8())
	if status == 401 and with_auth:
		logout()
	if status >= 200 and status < 300:
		return {"ok": true, "status": status, "data": data, "error": ""}
	var message := "Erro %d" % status
	if data is Dictionary and data.has("message"):
		message = str(data.message)
	return _fail(status, message)


func _apply_session(result: Dictionary) -> void:
	if result.ok and result.data is Dictionary:
		token = str(result.data.get("token", ""))
		user = result.data.get("user", {})
		active_player = {}
		logged_in.emit(user)


func _on_local_save() -> void:
	if has_active_player():
		_save_timer.start()


func _push_state_now() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var body := {"state": DataPersistenceManager.get_player_data()}
	var result := await request("PUT", "/players/%d/state" % int(active_player.id), body)
	if not result.ok:
		sync_failed.emit(result.error)
	return result


func _vocation_id_for(class_id: String) -> int:
	if _vocations_by_name.is_empty():
		var listed := await request("GET", "/vocations", null, false)
		if listed.ok:
			for v in listed.data.get("items", []):
				_vocations_by_name[str(v.get("name", "")).to_lower()] = int(v.get("id", 0))
	var wanted := str(CLASS_TO_VOCATION.get(class_id, class_id)).to_lower()
	return int(_vocations_by_name.get(wanted, 0))


func _clean_name(raw: String) -> String:
	var regex := RegEx.new()
	regex.compile("[^A-Za-zÀ-ÿ' -]")
	var cleaned := regex.sub(raw, "", true).strip_edges()
	if cleaned.length() < 3:
		cleaned = "Aventureiro"
	return cleaned.substr(0, 20)


func _fail(status: int, message: String) -> Dictionary:
	return {"ok": false, "status": status, "data": null, "error": message}


func _load_config() -> void:
	# The address can be changed without rebuilding the game by editing
	# user://api.cfg:  [api]  base_url="https://minha-api.exemplo.com"
	var from_settings := str(ProjectSettings.get_setting("tibia/api/base_url", ""))
	if not from_settings.is_empty():
		base_url = from_settings
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		base_url = str(cfg.get_value("api", "base_url", base_url))
