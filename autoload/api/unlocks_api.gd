class_name UnlocksApi
extends RefCounted
## What each level opens: the market, duels, guilds and the offline hunt.
## The levels come from the server, which is who refuses; the game only says it before.
## They stay on ApiClient, which keeps the public names and forwards to this file.

const MARKET := "market"
const DUEL := "duel"
const GUILD := "guild"
const OFFLINE_HUNT := "offlineHunt"

const TEXTS := {
	MARKET: "Comprar e vender no mercado abre no nível %d.",
	DUEL: "Os duelos abrem no nível %d.",
	GUILD: "Fundar uma guilda ou entrar numa abre no nível %d.",
	OFFLINE_HUNT: "A caça offline abre no nível %d.",
}

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Stores the levels the server sent with the characters; public so tests can feed it.
func set_unlocks(data: Variant) -> void:
	if data is Dictionary:
		_api.unlock_levels.merge(data, true)


func level_for(what: String) -> int:
	return int(_api.unlock_levels.get(what, 1))


func is_unlocked(what: String) -> bool:
	return PlayerInventory.player_level() >= level_for(what)


## Why this is still closed, or empty when it is open.
func locked_text(what: String) -> String:
	return "" if is_unlocked(what) else str(TEXTS[what]) % level_for(what)
