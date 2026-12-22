class_name AccountApi
extends RefCounted
## Account calls: log in, register, password reset, worlds and new characters.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node
## Vocation id on the server by lower-case name; read once.
var _vocations_by_name: Dictionary = {}


func _init(api: Node) -> void:
	_api = api


func login(email: String, password: String, stay_signed_in: bool = false) -> Dictionary:
	var result: Dictionary = await _api.request("POST", "/auth/login", {"email": email, "password": password}, false)
	_api.apply_session(result)
	if result.ok:
		await _remember_device(stay_signed_in)
	return result


## True when this device asked to stay signed in.
func can_resume() -> bool:
	return not RememberedLogin.token_for(_api.base_url).is_empty()


## Signs in with what this device keeps from the last time, without the password.
func resume() -> Dictionary:
	var kept := RememberedLogin.token_for(_api.base_url)
	if kept.is_empty():
		return _api.fail(401, ErrorText.of("UNAUTHORIZED"), "UNAUTHORIZED")
	var result: Dictionary = await _api.request("POST", "/auth/resume", {"token": kept}, false)
	if result.status == 401:
		RememberedLogin.clear()
	_api.apply_session(result)
	return result


## Signing out: this device no longer comes back without the password.
func forget_device() -> void:
	var kept := RememberedLogin.token_for(_api.base_url)
	if kept.is_empty():
		return
	RememberedLogin.clear()
	_api.request("POST", "/auth/forget", {"token": kept}, false)


## Right after signing in. A failure here only means typing the password next time.
func _remember_device(stay_signed_in: bool) -> void:
	forget_device()
	if not stay_signed_in:
		return
	var result: Dictionary = await _api.request("POST", "/auth/remember", {})
	if result.ok and result.data is Dictionary:
		RememberedLogin.keep(_api.base_url, str(result.data.get("token", "")))


## Creates the account and its first character in one step.  Nothing is
## saved on the server if any part fails (for example a taken name).
func register(email: String, password: String, character_name: String, class_id: String = "knight", server_id: int = 0, stay_signed_in: bool = false) -> Dictionary:
	var character := {
		"name": character_name.strip_edges(),
		"vocation": str(_api.CLASS_TO_VOCATION.get(class_id, class_id.capitalize())),
	}
	if server_id > 0:
		character["serverId"] = server_id
	var body := {"email": email.strip_edges(), "password": password, "character": character}
	var result: Dictionary = await _api.request("POST", "/auth/register", body, false)
	_api.apply_session(result)
	if result.ok and result.data is Dictionary and result.data.get("player") is Dictionary:
		_api.select_player(result.data.player)
	if result.ok:
		await _remember_device(stay_signed_in)
	return result


## Asks the server to e-mail a 6-digit code.  The answer is the same
## whether or not the address has an account.
func forgot_password(email: String) -> Dictionary:
	return await _api.request("POST", "/auth/forgot-password", {"email": email.strip_edges()}, false)


## Sets a new password with the code from the e-mail.
func reset_password(email: String, code: String, new_password: String) -> Dictionary:
	var body := {"email": email.strip_edges(), "code": code.strip_edges(), "password": new_password}
	return await _api.request("POST", "/auth/reset-password", body, false)


## Worlds the player can pick when creating a character.
func list_servers() -> Dictionary:
	return await _api.request("GET", "/servers", null, false)


## Creates another character on the logged-in account.
func create_player(character_name: String, class_id: String, server_id: int = 0) -> Dictionary:
	var vocation_id := await _vocation_id_for(class_id)
	if vocation_id <= 0:
		return _api.fail(404, "Essa vocação não existe no servidor.")
	var body := {"name": character_name.strip_edges(), "vocationId": vocation_id}
	if server_id > 0:
		body["serverId"] = server_id
	return await _api.request("POST", "/players", body)


## The game class for a character from the server, by its vocation; empty when
## the server's vocations could not be read.
func class_for_player(player: Dictionary) -> String:
	if await _vocation_id_for("knight") == 0:
		return ""
	var raw: Variant = player.get("vocationId")
	var vocation_id := int(raw) if raw is int or raw is float else 0
	for class_id in ["knight", "paladin", "sorcerer", "druid"]:
		if int(_vocations_by_name.get(str(_api.CLASS_TO_VOCATION[class_id]).to_lower(), -1)) == vocation_id:
			return class_id
	return "knight"


func _vocation_id_for(class_id: String) -> int:
	if _vocations_by_name.is_empty():
		var listed: Dictionary = await _api.request("GET", "/vocations", null, false)
		if listed.ok and listed.data is Dictionary:
			for v in listed.data.get("items", []):
				_vocations_by_name[str(v.get("name", "")).to_lower()] = int(v.get("id", 0))
	var wanted := str(_api.CLASS_TO_VOCATION.get(class_id, class_id)).to_lower()
	return int(_vocations_by_name.get(wanted, 0))
