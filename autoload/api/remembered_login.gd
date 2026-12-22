class_name RememberedLogin
extends RefCounted
## The token of "Continuar conectado" on this device. It is not the password:
## it is only good for asking the server for a new session, and the server
## stops taking it when the player signs out or changes the password.

const PATH := "user://login.cfg"
const SECTION := "login"


## The token kept for this server, or empty. Another server never gets it.
static func token_for(server: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or str(cfg.get_value(SECTION, "server", "")) != server:
		return ""
	return str(cfg.get_value(SECTION, "token", ""))


static func keep(server: String, token: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "server", server)
	cfg.set_value(SECTION, "token", token)
	if cfg.save(PATH) != OK:
		push_warning("Não deu para guardar o login neste aparelho.")


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
