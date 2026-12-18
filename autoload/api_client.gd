extends Node
## Talks to the tibia-back-end API.  Every call returns a Dictionary:
## { "ok": bool, "status": int, "data": Variant, "error": String }.
## status 0 means the server could not be reached.  The game plays only
## through the server: the account, the characters and the save all live
## in the remote database, and the local save is just a copy of it.

signal logged_in(user: Dictionary)
signal logged_out
signal sync_failed(message: String)
## The active character's gems, as the server counts them.
signal gems_changed(gems: int)
## The server's gold for the active character changed (-1 while unknown).
signal gold_changed(gold: int)
signal daily_creature_changed(creature: Dictionary)
signal timed_events_changed(events: Dictionary)
signal idle_training_changed(status: Dictionary)
signal daily_boss_changed(boss: Dictionary)
signal forge_changed(tiers: Dictionary)
signal enchantments_changed(active: Dictionary)
## The outfits the character owns or the one they wear changed.
signal outfits_changed
## The bag and gear the server keeps for the active character (GET /players/:id/items).
signal items_changed(view: Dictionary)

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
## Gems of the active character, read from the server; -1 until known.
var gems := -1
## Gold lives on the server; -1 until the first answer.
var gold := -1
## The daily prize and what merchants still pay today, from GET /players/:id/gold.
var gold_wallet: Dictionary = {}
## What the server charges to get back up in a stage.
var revive_cost := 15
## Today's creature from the server ({family, name, description,
## experienceMultiplier}); empty until known or when there is none.
var daily_creature: Dictionary = {}
## Last answer of GET /events: {active: [...], upcoming: [...]}, each with title, description and when.
var timed_events: Dictionary = {}
var _daily_creature_day := ""
## Danger levels: what the server allows per stage and the level of the trip
## being played (0 = normal). The rules mirror the server's DANGER_RULES.
var danger_rules := {"maxLevel": 5, "monsterHealthPerLevel": 0.3, "monsterDamagePerLevel": 0.15, "experiencePerLevel": 0.25, "gemsPerLevel": 2}
var danger_unlocked: Dictionary = {}
var current_danger := 0
## Idle training from the server: {training, elapsedSeconds, experienceReady,
## rules}. _idle_training_read_at is when it was read, to count on locally.
var idle_training: Dictionary = {}
var _idle_training_read_at := 0.0
## Today's boss for the active character: {day, bonusGems, stage: {id, title,
## levelRequired} or null, claimed}. Empty until known.
var daily_boss: Dictionary = {}
## Forged tiers of the active character's items, by item key ({"sword_rusty": 2}),
## and the forge rules from the server (costs, chances, bonusPerTier, maxTier).
var forge_tiers: Dictionary = {}
## Active enchantments by kind, each with the unix time it ends, and the rules
## from the server (kinds with title, cost and what each adds).
var enchantments: Dictionary = {}
var enchantment_rules: Dictionary = {}
## Outfits (home_outfit): the catalog, the keys the character owns and the key
## they wear ("" or "aventureiro" is the free adventurer's outfit).
var outfit_catalog: Array = []
var owned_outfits: Array = ["aventureiro"]
var worn_outfit: String = ""
## The item (key) each running enchantment is on; its bonus counts only while worn.
var enchantment_items: Dictionary = {}
## Bag changes go to the server one at a time, in the order they were made here.
var _items_busy := false
var _items_queue: Array = []
var forge_rules := {"maxTier": 5, "costs": [300, 600, 1200, 2000, 3000], "chances": [100, 85, 70, 55, 40], "bonusPerTier": 0.1}


func _ready() -> void:
	_load_config()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SECONDS
	_save_timer.timeout.connect(_push_state_now)
	add_child(_save_timer)
	if DataPersistenceManager != null:
		DataPersistenceManager.player_data_saved.connect(_on_local_save)
	var network := get_node_or_null("/root/NetworkManager")
	if network != null and network.has_signal("gems_updated"):
		network.gems_updated.connect(_set_gems)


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


## Asks the server to e-mail a 6-digit code.  The answer is the same
## whether or not the address has an account.
func forgot_password(email: String) -> Dictionary:
	return await request("POST", "/auth/forgot-password", {"email": email.strip_edges()}, false)


## Sets a new password with the code from the e-mail.
func reset_password(email: String, code: String, new_password: String) -> Dictionary:
	var body := {"email": email.strip_edges(), "code": code.strip_edges(), "password": new_password}
	return await request("POST", "/auth/reset-password", body, false)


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
	set_forge({"upgrades": []})
	set_enchantments({"active": []})
	owned_outfits = ["aventureiro"]
	worn_outfit = str(player.get("outfitName", ""))
	refresh_outfits()
	_set_gems(-1)
	refresh_gems()
	gold_wallet = {}
	_set_gold(-1)
	refresh_gold()
	refresh_items()


func logout() -> void:
	token = ""
	user = {}
	active_player = {}
	_set_gems(-1)
	logged_out.emit()


# --- Characters -------------------------------------------------------------

func list_players() -> Dictionary:
	return await request("GET", "/players")


## Loads the server save into the game, or uploads the local one if the
## server has none yet.
func sync_active_player(class_id: String = "") -> Dictionary:
	if not has_active_player():
		return _fail(0, "Nenhum personagem conectado.")
	var path := "/players/%d/state" % int(active_player.id)
	var remote := await request("GET", path)
	if not remote.ok:
		return remote
	var has_save: bool = remote.data is Dictionary \
		and remote.data.get("state") is Dictionary \
		and not (remote.data.get("state") as Dictionary).is_empty()
	if not has_save:
		# A new character starts from a fresh save, never from whatever
		# another account or character left on this device.
		DataPersistenceManager.replace_player_data({}, false)
		_prepare_class(class_id)
		return await _push_state_now()
	DataPersistenceManager.replace_player_data(remote.data.state, false)
	_prepare_class(class_id)
	return remote


func _prepare_class(class_id: String) -> void:
	if class_id.is_empty():
		return
	DataPersistenceManager.ensure_class(class_id)
	DataPersistenceManager.set_class_stat(class_id, "unlocked", true)
	DataPersistenceManager.set_current_class(class_id)
	_adopt_server_level(class_id)


## The server is what grows a character's level. The save may show more (from
## before the server counted experience), but it never stays below the server.
func apply_server_level(level: int, experience: int) -> void:
	if not has_active_player() or level < 1:
		return
	active_player["level"] = level
	active_player["experience"] = max(experience, 0)
	_adopt_server_level(DataPersistenceManager.get_current_class())


func _adopt_server_level(class_id: String) -> void:
	if class_id.is_empty() or not has_active_player():
		return
	var server_level := int(active_player.get("level", 1))
	var server_xp := int(active_player.get("experience", 0))
	var saved_level := int(DataPersistenceManager.get_class_stat(class_id, "level", 1))
	var saved_xp := int(DataPersistenceManager.get_class_stat(class_id, "xp", 0))
	if server_level < saved_level or (server_level == saved_level and server_xp <= saved_xp):
		return
	DataPersistenceManager.set_class_stat(class_id, "level", server_level)
	DataPersistenceManager.set_class_stat(class_id, "xp", server_xp)
	DataPersistenceManager.set_player_stat("level", server_level)
	DataPersistenceManager.set_player_stat("xp", server_xp)


## Asks the server to start timing a stage run. The server keeps the clock,
## so a run only counts if it was started here first.
func start_stage_run(stage_id: String) -> Dictionary:
	_run = {}
	if not has_active_player() or stage_id.is_empty():
		return _fail(0, "Offline")
	var path := "/players/%d/stages/%s/start" % [int(active_player.id), stage_id]
	var result := await request("POST", path, {"danger": current_danger})
	if result.ok:
		_run = {"stage_id": stage_id, "run_id": str(result.data.runId)}
	return result


## Starts a run for the stage whose scene is open, if it is one.
func start_stage_run_for_scene(scene_path: String) -> void:
	for stage in StageRegistry.all():
		if str(stage.get("scene", "")) == scene_path:
			await start_stage_run(str(stage.get("id", "")))
			return


# --- Creature of the day ---------------------------------------------------

## Asks the server for today's creature; needs no login. Keeps the last answer
## when the server can't be reached.
func refresh_daily_creature() -> Dictionary:
	var result := await request("GET", "/daily-creature", null, false)
	if result.ok and result.data is Dictionary:
		set_daily_creature(result.data)
	return result


# --- Timed events ----------------------------------------------------------

## Asks the server which timed events run now and which come next; needs no
## login. Keeps the last answer when the server can't be reached.
func refresh_timed_events() -> Dictionary:
	var result := await request("GET", "/events", null, false)
	if result.ok and result.data is Dictionary:
		timed_events = result.data
		timed_events_changed.emit(timed_events)
	return result


## One line for the town banner: the running event, else the next one.
func timed_event_text(events: Dictionary) -> String:
	var active: Array = events.get("active", []) if events.get("active") is Array else []
	if not active.is_empty() and active[0] is Dictionary:
		var e: Dictionary = active[0]
		return "%s agora: %s Vale %s." % [str(e.get("title", "")), str(e.get("description", "")), str(e.get("when", ""))]
	var upcoming: Array = events.get("upcoming", []) if events.get("upcoming") is Array else []
	if not upcoming.is_empty() and upcoming[0] is Dictionary:
		var n: Dictionary = upcoming[0]
		return "Próximo evento: %s, %s." % [str(n.get("title", "")), str(n.get("when", ""))]
	return ""


# --- Daily boss --------------------------------------------------------------

## Reads which stage boss pays a bonus today for the active character.
func refresh_daily_boss() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/daily-boss" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_daily_boss(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_daily_boss(data: Dictionary) -> void:
	daily_boss = data.duplicate()
	daily_boss_changed.emit(daily_boss)


## The id of today's boss stage, or "" when there is none or it was already paid.
func daily_boss_stage_id() -> String:
	var stage: Variant = daily_boss.get("stage")
	if not stage is Dictionary or bool(daily_boss.get("claimed", false)):
		return ""
	return str((stage as Dictionary).get("id", ""))


# --- Forge -------------------------------------------------------------------

## Reads how far the active character forged each item.
func refresh_forge() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/forge" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_forge(result.data)
	return result


## One try at the next tier; the server rolls and takes the gems.
func forge_item(item_key: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para usar a forja.")
	var result := await request("POST", "/players/%d/forge" % int(active_player.id), {"item": item_key})
	if result.ok and result.data is Dictionary:
		_set_gold(int(result.data.get("gold", gold)))
		forge_tiers[item_key] = int(result.data.get("tier", forge_tier(item_key)))
		forge_changed.emit(forge_tiers)
	return result


## Stores the server's answer; public so tests can feed it.
func set_forge(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		forge_rules = (data["rules"] as Dictionary).duplicate()
	forge_tiers = {}
	for entry in data.get("upgrades", []):
		if entry is Dictionary:
			forge_tiers[str(entry.get("itemKey", ""))] = int(entry.get("tier", 0))
	forge_changed.emit(forge_tiers)


func forge_tier(item_key: String) -> int:
	return int(forge_tiers.get(item_key, 0))


## What the item's forged tier adds to one of its numbers (attack, defense, armor).
func forge_bonus(item_key: String, base: int) -> int:
	var tier := forge_tier(item_key)
	if tier <= 0 or base <= 0:
		return 0
	return maxi(tier, int(floor(float(base) * float(forge_rules.get("bonusPerTier", 0.1)) * tier)))


# --- Guilds ------------------------------------------------------------------
# Every answer about the character's guild comes back as the same view:
# {rules, guild, role, members, requests, pendingRequest}.

func guild_info() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para ver as guildas.")
	return await request("GET", "/players/%d/guild" % int(active_player.id))


func list_guilds(search: String = "") -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para ver as guildas.")
	return await request("GET", "/guilds?search=%s" % search.uri_encode())


func create_guild(guild_name: String, description: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para fundar uma guilda.")
	var result := await request("POST", "/players/%d/guild" % int(active_player.id), {"name": guild_name, "description": description})
	if result.ok:
		refresh_gems()
	return result


# --- Ranking ----------------------------------------------------------------

## Characters by level in one level range ("todos", "1-9", "10-29", "30-59", "60+").
func ranking(bracket: String = "todos", page_size: int = 30) -> Dictionary:
	return await request("GET", "/ranking?bracket=%s&pageSize=%d" % [bracket.uri_encode(), page_size], null, false)


## The account's loyalty: days played, level, title and stage experience bonus.
func loyalty() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("GET", "/players/%d/loyalty" % int(active_player.id))


## The ranked duel table of this season (the game's calendar month).
func duel_table() -> Dictionary:
	return await request("GET", "/duels", null, false)


## The active character's place this season, duels left today and latest duels.
func my_duels() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("GET", "/players/%d/duels" % int(active_player.id))


## Where the active character stands in their own level range and overall.
func my_ranking() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("GET", "/players/%d/ranking" % int(active_player.id))


# --- Player market --------------------------------------------------------
# Offers are paid in gems, which only the server moves. The bag stays in the
# game: it gives up an item once the server takes the offer, and receives one
# once a purchase or a take-back is confirmed.

## The market's numbers; replaced by what the server sends.
var market_rules := {"maxListings": 10, "minPrice": 2, "maxPrice": 100000, "maxQuantity": 100, "feePercent": 5, "days": 7}


## Offers on sale by everyone, newest first.
func market_offers(search: String = "") -> Dictionary:
	var path := "/market?pageSize=40"
	if not search.strip_edges().is_empty():
		path += "&search=%s" % search.strip_edges().uri_encode()
	var result := await request("GET", path, null, false)
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		market_rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## The active character's own offers, including the ones that are no longer on sale.
func my_market() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/market" % int(active_player.id))
	if result.ok and result.data is Dictionary and result.data.get("rules") is Dictionary:
		market_rules = (result.data["rules"] as Dictionary).duplicate()
	return result


## Puts an offer on the market, priced in "gold" or "gems" as the seller picks.
func market_sell(item_key: String, quantity: int, price: int, currency: String = "gold") -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var body := {"item": item_key, "quantity": quantity, "price": price, "currency": currency if currency in ["gold", "gems"] else "gold"}
	await _items_idle()
	var result := await request("POST", "/players/%d/market" % int(active_player.id), body)
	if result.ok and result.data is Dictionary:
		apply_items(result.data.get("items"))
	return result


func market_buy(listing_id: int) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	await _items_idle()
	var result := await request("POST", "/players/%d/market/%d/buy" % [int(active_player.id), listing_id])
	if result.ok and result.data is Dictionary:
		apply_items(result.data.get("items"))
		if result.data.has("gold"):
			_set_gold(int(result.data.gold))
		if result.data.has("gems"):
			_set_gems(int(result.data.gems))
	return result


func market_cancel(listing_id: int) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	await _items_idle()
	var result := await request("POST", "/players/%d/market/%d/cancel" % [int(active_player.id), listing_id])
	if result.ok and result.data is Dictionary:
		apply_items(result.data.get("items"))
	return result


## What the seller receives for an offer at this price.
func market_payout(price: int) -> int:
	var fee := maxi(1, int(ceil(float(price) * float(market_rules.get("feePercent", 5)) / 100.0)))
	return maxi(price - fee, 0)


func request_guild(guild_id: int) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("POST", "/players/%d/guild/requests" % int(active_player.id), {"guildId": guild_id})


func cancel_guild_request() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("DELETE", "/players/%d/guild/requests" % int(active_player.id))


func answer_guild_request(request_id: int, accept: bool) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("POST", "/players/%d/guild/requests/%d/%s" % [int(active_player.id), request_id, "accept" if accept else "reject"], {})


func leave_guild() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("POST", "/players/%d/guild/leave" % int(active_player.id), {})


func remove_guild_member(member_id: int) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	return await request("POST", "/players/%d/guild/members/%d/remove" % [int(active_player.id), member_id], {})


# --- Outfits -----------------------------------------------------------------

func refresh_outfits() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/outfits" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Buys an outfit with gems (once) and puts it on.
func buy_outfit(key: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para comprar trajes.")
	var result := await request("POST", "/players/%d/outfits/buy" % int(active_player.id), {"outfit": key})
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Puts on an outfit the character owns.
func wear_outfit(key: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para vestir trajes.")
	var result := await request("POST", "/players/%d/outfits/wear" % int(active_player.id), {"outfit": key})
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_outfits(data: Dictionary) -> void:
	if data.get("catalog") is Array:
		outfit_catalog = (data["catalog"] as Array).duplicate(true)
	if data.get("owned") is Array:
		owned_outfits = (data["owned"] as Array).duplicate()
	if data.has("worn"):
		var worn := str(data["worn"])
		worn_outfit = "" if worn == "aventureiro" else worn
		if not active_player.is_empty():
			active_player["outfitName"] = worn_outfit
	if data.has("gems"):
		_set_gems(int(data["gems"]))
	outfits_changed.emit()


# --- Enchantments ------------------------------------------------------------

func refresh_enchantments() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/enchantments" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_enchantments(result.data)
	return result


## Puts or renews an enchantment on the worn weapon or armor. The server reads
## the worn item and the materials from the bag it keeps, takes the gold and the
## materials, and sends the bag back.
func enchant(kind: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para usar encantamentos.")
	await _items_idle()
	var result := await request("POST", "/players/%d/enchantments" % int(active_player.id), {"kind": kind})
	if result.ok and result.data is Dictionary:
		_set_gold(int(result.data.get("gold", gold)))
		apply_items(result.data.get("items"))
		set_enchantments(result.data)
	return result


## Stores the server's answer; public so tests can feed it. Times left are
## turned into the local clock, so they count down without asking again.
func set_enchantments(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		enchantment_rules = (data["rules"] as Dictionary).duplicate(true)
	var now := Time.get_unix_time_from_system()
	enchantments = {}
	enchantment_items = {}
	for entry in data.get("active", []):
		if entry is Dictionary:
			var kind := str(entry.get("kind", ""))
			enchantments[kind] = now + float(entry.get("secondsLeft", 0))
			enchantment_items[kind] = str(entry.get("itemKey", ""))
	enchantments_changed.emit(enchantments)


## The item an enchantment is on; "" when none.
func enchantment_item(kind: String) -> String:
	return str(enchantment_items.get(kind, ""))


## Seconds left of one enchantment; 0 when it is not running.
func enchantment_seconds_left(kind: String) -> int:
	return maxi(0, int(float(enchantments.get(kind, 0.0)) - Time.get_unix_time_from_system()))


## What the running enchantments add: damage_percent, defense and max_health.
func enchantment_bonuses() -> Dictionary:
	var bonus := {"damage_percent": 0.0, "defense": 0.0, "max_health": 0.0}
	var kinds: Dictionary = enchantment_rules.get("kinds", {}) if enchantment_rules.get("kinds") is Dictionary else {}
	for kind in enchantments:
		if enchantment_seconds_left(kind) <= 0 or not kinds.get(kind) is Dictionary:
			continue
		var rule: Dictionary = kinds[kind]
		if not _enchanted_item_worn(kind, str(rule.get("slot", ""))):
			continue
		bonus["damage_percent"] += float(rule.get("damagePercent", 0))
		bonus["defense"] += float(rule.get("defense", 0))
		bonus["max_health"] += float(rule.get("maxHealth", 0))
	return bonus


func _enchanted_item_worn(kind: String, slot: String) -> bool:
	var item_key := enchantment_item(kind)
	var inventory := get_node_or_null("/root/PlayerInventory")
	if item_key.is_empty() or slot.is_empty() or inventory == null:
		return false
	return inventory.equipped(slot) == item_key


# --- Idle training -----------------------------------------------------------

## Reads whether the active character is training at the camp and what it earned.
func refresh_idle_training() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/training" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_idle_training(result.data)
	return result


func start_idle_training() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("POST", "/players/%d/training/start" % int(active_player.id), {})
	if result.ok and result.data is Dictionary:
		set_idle_training(result.data)
	return result


## Ends training; the server gives the experience it earned.
func claim_idle_training() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("POST", "/players/%d/training/claim" % int(active_player.id), {})
	if result.ok and result.data is Dictionary:
		var xp: Variant = result.data.get("experience")
		if xp is Dictionary:
			apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
		set_idle_training({"training": false, "elapsedSeconds": 0, "experienceReady": 0, "rules": idle_training.get("rules", {})})
	return result


## Stores the server's answer; public so tests can feed it.
func set_idle_training(data: Dictionary) -> void:
	idle_training = data.duplicate()
	_idle_training_read_at = Time.get_unix_time_from_system()
	idle_training_changed.emit(idle_training)


func is_idle_training() -> bool:
	return bool(idle_training.get("training", false))


## Experience the training has earned by now, counted on from the last read
## with the server's rules. The server still decides what is paid.
func idle_training_experience_now() -> int:
	if not is_idle_training():
		return 0
	var rules: Dictionary = idle_training.get("rules", {}) if idle_training.get("rules") is Dictionary else {}
	var per_hour := float(rules.get("experiencePerHour", 6))
	var max_hours := float(rules.get("maxHours", 12))
	var min_minutes := float(rules.get("minMinutes", 10))
	var seconds := float(idle_training.get("elapsedSeconds", 0)) + maxf(0.0, Time.get_unix_time_from_system() - _idle_training_read_at)
	if seconds < min_minutes * 60.0:
		return 0
	return int(floor(minf(seconds, max_hours * 3600.0) / 3600.0 * per_hour))


## Stores the server's answer; public so tests can feed it.
func set_daily_creature(data: Dictionary) -> void:
	var creature: Variant = data.get("creature")
	daily_creature = creature if creature is Dictionary else {}
	_daily_creature_day = str(data.get("day", ""))
	daily_creature_changed.emit(daily_creature)


## How much more experience a monster of this family leaves today (1 = normal).
func daily_experience_multiplier(family: String) -> float:
	if family.is_empty() or daily_creature.is_empty():
		return 1.0
	if str(daily_creature.get("family", "")) != family:
		return 1.0
	return maxf(1.0, float(daily_creature.get("experienceMultiplier", 1.0)))


# --- Danger levels ---------------------------------------------------------

## Reads which danger level each stage is open to for the active character.
func refresh_danger_levels() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/stages/danger" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_danger_levels(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_danger_levels(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		danger_rules.merge(data.rules, true)
	danger_unlocked = {}
	for item in data.get("items", []):
		if item is Dictionary:
			danger_unlocked[str(item.get("stageId", ""))] = int(item.get("unlocked", 0))


func danger_unlocked_for(stage_id: String) -> int:
	return int(danger_unlocked.get(stage_id, 0))


func danger_health_multiplier() -> float:
	return 1.0 + float(danger_rules.get("monsterHealthPerLevel", 0.0)) * current_danger


func danger_damage_multiplier() -> float:
	return 1.0 + float(danger_rules.get("monsterDamagePerLevel", 0.0)) * current_danger


func danger_experience_multiplier() -> float:
	return 1.0 + float(danger_rules.get("experiencePerLevel", 0.0)) * current_danger


# --- Gems -------------------------------------------------------------------
# Only the server adds or takes gems; the game just shows the count.

func refresh_gems() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/gems" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		revive_cost = int(result.data.get("reviveCost", revive_cost))
		_set_gems(int(result.data.get("gems", 0)))
	return result


## The active character's three tasks for today, drawn by the server.
func daily_tasks() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para ver as tarefas do dia.")
	return await request("GET", "/players/%d/daily-tasks" % int(active_player.id))


## Collects a finished task; the server pays the gems once.
func claim_daily_task(task_key: String) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para receber a recompensa.")
	var path := "/players/%d/daily-tasks/%s/claim" % [int(active_player.id), task_key.uri_encode()]
	var result := await request("POST", path)
	if result.ok and result.data is Dictionary:
		_set_gems(int(result.data.get("gems", gems)))
	return result


## Pays the revive in the stage being played: online through the world
## server, solo through the run the server is timing.
func revive_in_stage() -> Dictionary:
	var network := get_node_or_null("/root/NetworkManager")
	if network != null and not str(network.in_stage).is_empty():
		var reply: Dictionary = await network.revive()
		return {"ok": bool(reply.get("ok", false)), "error": str(reply.get("message", ""))}
	if not has_active_player():
		return _fail(0, "Entre com sua conta para usar gemas.")
	if _run.is_empty():
		return _fail(0, "Esta partida não foi iniciada no servidor.")
	var path := "/players/%d/stages/%s/revive" % [int(active_player.id), str(_run.stage_id)]
	var result := await request("POST", path, {"runId": _run.run_id})
	if result.ok and result.data is Dictionary:
		_set_gems(int(result.data.get("gems", 0)))
	return result


func _set_gems(value: int) -> void:
	if value == gems:
		return
	gems = value
	gems_changed.emit(gems)


# --- Gold -------------------------------------------------------------------
# Gold lives on the server (home_player.balance). The game shows it and asks the
# server for every change: merchant purchases and sales, the daily prize, the
# forge, enchantments and guild founding.

func refresh_gold() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	var result := await request("GET", "/players/%d/gold" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		set_gold_wallet(result.data)
	return result


## Stores the wallet answer; public so tests can feed it.
func set_gold_wallet(data: Dictionary) -> void:
	gold_wallet = data.duplicate(true)
	_set_gold(int(data.get("gold", gold)))


func daily_gold_available() -> bool:
	var daily: Variant = gold_wallet.get("daily")
	return daily is Dictionary and bool(daily.get("available", false))


func claim_daily_gold() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para receber a recompensa.")
	var result := await request("POST", "/players/%d/gold/daily" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		_set_gold(int(result.data.get("balance", gold)))
		if gold_wallet.get("daily") is Dictionary:
			gold_wallet.daily["available"] = false
	return result


## Buys from a merchant ("" is the town market); the server takes the gold.
func shop_buy(merchant: String, item_key: String, quantity: int = 1) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para comprar.")
	var body := {"merchant": merchant, "item": item_key, "quantity": quantity}
	await _items_idle()
	var result := await request("POST", "/players/%d/shop/buy" % int(active_player.id), body)
	if result.ok and result.data is Dictionary:
		_set_gold(int(result.data.get("gold", gold)))
		apply_items(result.data.get("items"))
	return result


## Sells to a merchant from the bag the server keeps; the server pays the gold.
func shop_sell(item_key: String, quantity: int = 1) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Entre com sua conta para vender.")
	var body := {"item": item_key, "quantity": quantity}
	await _items_idle()
	var result := await request("POST", "/players/%d/shop/sell" % int(active_player.id), body)
	if result.ok and result.data is Dictionary:
		_set_gold(int(result.data.get("gold", gold)))
		apply_items(result.data.get("items"))
	return result


func _set_gold(value: int) -> void:
	if value == gold:
		return
	gold = value
	gold_changed.emit(gold)


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared and the kills.
func report_stage_run(stage_id: String, cleared: bool, kills: int = 0) -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	if _run.is_empty() or str(_run.get("stage_id", "")) != stage_id:
		return _fail(0, "Esta partida não foi iniciada no servidor")
	var body := {"runId": _run.run_id, "cleared": cleared, "kills": max(kills, 0)}
	_run = {}
	var result := await request("POST", "/players/%d/stages/%s/runs" % [int(active_player.id), stage_id], body)
	if result.ok and result.data is Dictionary and result.data.get("gems") is Dictionary:
		_set_gems(int(result.data.gems.get("balance", gems)))
	if result.ok and result.data is Dictionary and result.data.get("gold") is Dictionary:
		_set_gold(int(result.data.gold.get("balance", gold)))
	if result.ok and result.data is Dictionary and result.data.get("experience") is Dictionary:
		var xp: Dictionary = result.data.experience
		apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
	if result.ok and result.data is Dictionary:
		apply_items(result.data.get("items"))
	return result


# --- Bag and gear (kept by the server) -------------------------------------

## Reads the bag and the worn items the server keeps.
func refresh_items() -> Dictionary:
	if not has_active_player():
		return _fail(0, "Offline")
	await _items_idle()
	var result := await request("GET", "/players/%d/items" % int(active_player.id))
	if result.ok and result.data is Dictionary:
		apply_items(result.data)
	return result


## Hands the server's bag to the game. Ignored while changes made here are
## still on their way, so a late answer never undoes them; the last answer wins.
func apply_items(view: Variant) -> void:
	if not (view is Dictionary) or not (view as Dictionary).has("bag"):
		return
	if _items_busy or not _items_queue.is_empty():
		return
	items_changed.emit(view)


## Sends one bag change ("equip", "unequip", "move", "use" or "discard"). Changes
## go out one at a time in order. When the server refuses one, the game takes
## the server's bag again.
func items_action(action: String, body: Dictionary) -> void:
	if not has_active_player():
		return
	_items_queue.append([action, body])
	if _items_busy:
		return
	_items_busy = true
	var last: Dictionary = {}
	var refused := false
	while not _items_queue.is_empty():
		var next: Array = _items_queue.pop_front()
		var result := await request("POST", "/players/%d/items/%s" % [int(active_player.id), str(next[0])], next[1])
		if result.ok and result.data is Dictionary:
			var data: Dictionary = result.data
			last = data.get("items", data) if data.get("items") is Dictionary else data
		else:
			refused = true
			sync_failed.emit(str(result.get("error", "")))
	_items_busy = false
	if refused or last.is_empty():
		refresh_items()
	else:
		apply_items(last)


func _items_idle() -> void:
	while _items_busy:
		await get_tree().process_frame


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
	if status >= 200 and status < 300:
		return {"ok": true, "status": status, "data": data, "error": ""}
	var message := "Erro %d" % status
	if data is Dictionary and data.has("message"):
		message = str(data.message)
	var failed := _fail(status, message)
	if data is Dictionary and data.has("error"):
		failed["code"] = str(data.error)
	return failed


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
