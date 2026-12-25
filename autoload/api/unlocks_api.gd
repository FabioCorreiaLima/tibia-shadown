class_name UnlocksApi
extends ApiPart
## What each level opens: the market, duels, guilds and the offline hunt.
## The levels come from the server, which is who refuses; the game only says it before.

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

## The level that opens each thing. Mirrors the server's UNLOCK_RULES until it answers.
var levels := {MARKET: 10, DUEL: 10, GUILD: 20, OFFLINE_HUNT: 30}


## Stores the levels the server sent with the characters; public so tests can feed it.
func apply(data: Variant) -> void:
	if data is Dictionary:
		levels.merge(data, true)


func level_for(what: String) -> int:
	return int(levels.get(what, 1))


func is_unlocked(what: String) -> bool:
	return PlayerInventory.player_level() >= level_for(what)


## Why this is still closed, or empty when it is open.
func locked_text(what: String) -> String:
	return "" if is_unlocked(what) else str(TEXTS[what]) % level_for(what)
