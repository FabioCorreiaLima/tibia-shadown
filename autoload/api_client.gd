extends Node
## Talks to the tibia-back-end API.  Every call returns a Dictionary:
## { "ok": bool, "status": int, "data": Variant, "error": String }.
## status 0 means the server could not be reached.  The game plays only
## through the server: the account, the characters and the save all live
## in the remote database, and the local save is just a copy of it.

signal sync_failed(message: String)
## The active character's gems, as the server counts them.
signal gems_changed(gems: int)
## The server's gold for the active character changed (-1 while unknown).
signal gold_changed(gold: int)
signal daily_creature_changed(creature: Dictionary)
signal timed_events_changed(events: Dictionary)
signal idle_training_changed(status: Dictionary)
signal stamina_changed
signal daily_boss_changed(boss: Dictionary)
signal forge_changed(tiers: Dictionary)
signal enchantments_changed(active: Dictionary)
signal wear_changed
## The outfits the character owns or the one they wear changed.
signal outfits_changed
## The bag and gear the server keeps for the active character (GET /players/:id/items).
signal items_changed(view: Dictionary)

const CONFIG_PATH := "user://api.cfg"
const DEFAULT_BASE_URL := "https://tibia-back-end.onrender.com"
const TIMEOUT_SECONDS := 8.0
const SAVE_DEBOUNCE_SECONDS := 2.0
## Wait before sending again a save the server did not take.
const SAVE_RETRY_SECONDS := 15.0
const LOGIN_SCENE := "res://ui/scenes/LoginScreen.tscn"
## Code of an answer that came after the player picked another character.
const OTHER_CHARACTER := "OTHER_CHARACTER"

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

## The session ended by itself; the login screen tells the player and clears it.
var session_ended := false
## The server's save is already loaded, so changes made here may be sent.
var save_synced := false

var _save_timer: Timer
## Grows each time another character is picked, to know late answers.
var _character_turn := 0
## The hunt the server is timing over HTTP: {stage_id, run_id}; empty when none.
var stage_run: Dictionary = {}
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
## Danger levels: what the server allows per stage and the level of the trip
## being played (0 = normal). The rules mirror the server's DANGER_RULES.
var danger_rules := {"maxLevel": 10, "monsterHealthPerLevel": 0.3, "monsterDamagePerLevel": 0.15, "experiencePerLevel": 0.25, "gemsPerLevel": 2}
var danger_unlocked: Dictionary = {}
## The level that opens each thing, by the names in UnlocksApi. Mirrors the server's UNLOCK_RULES.
var unlock_levels := {"market": 10, "duel": 10, "guild": 20, "offlineHunt": 30}
var current_danger := 0
## Idle training from the server: {training, elapsedSeconds, experienceReady,
## rules}.
var idle_training: Dictionary = {}
## Stamina from the server: {current, max, secondsPerPoint, nextIn, costs}; empty until known.
var stamina: Dictionary = {}
## Today's boss for the active character: {day, bonusGems, stage: {id, title,
## levelRequired} or null, claimed}. Empty until known.
var daily_boss: Dictionary = {}
## Forged tiers of the active character's items, by item key ({"faca": 2}),
## and the forge rules from the server (costs, chances, bonusPerTier, maxTier).
var forge_tiers: Dictionary = {}
## Dust of the active character: dismantled items leave it, the forge spends it.
var dust := 0
## Uses left by kind of item ({"faca": 12}; missing: as good as new) and what the
## smith charges for each lost use, by rarity.
var wear: Dictionary = {}
var wear_rules: Dictionary = {}
## Active enchantments by kind, each with the uses left, and the rules
## from the server (kinds with title, cost and what each adds).
var enchantments: Dictionary = {}
var enchantment_rules: Dictionary = {}
## The gold in the bank, what it earns and the rules, from GET /players/:id/bank.
var bank: Dictionary = {}
## The chests of the banker, from GET /chests.
var chest_rules: Dictionary = {}
## The roulette, from GET /players/:id/roulette: {wheels, spinsPerDay, spinsLeft}.
var roulette: Dictionary = {}
## Outfits (home_outfit): the catalog, the keys the character owns and the key
## they wear ("" or "aventureiro" is the free adventurer's outfit).
var outfit_catalog: Array = []
var owned_outfits: Array = ["aventureiro"]
var worn_outfit: String = ""
## The item (key) each running enchantment is on; its bonus counts only while worn.
var enchantment_items: Dictionary = {}
## The forge's numbers (FORGE_RULES of the server), empty until the first answer.
var forge_rules: Dictionary = {}


func _ready() -> void:
	_load_config()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SECONDS
	_save_timer.timeout.connect(push_state_now)
	add_child(_save_timer)
	SaveManager.saved.connect(_on_local_save)
	NetworkManager.gems_updated.connect(set_gems)


func is_logged_in() -> bool:
	return not token.is_empty()


func has_active_player() -> bool:
	return is_logged_in() and active_player.has("id")


## The server says who is a game master (GM): an account that tests the game.
func is_gm() -> bool:
	return has_active_player() and active_player.get("isGm") == true


# --- Account ---------------------------------------------------------------

var _account_api := AccountApi.new(self)


func login(email: String, password: String, stay_signed_in: bool = false) -> Dictionary:
	return await _account_api.login(email, password, stay_signed_in)


## True when this device can sign in by itself ("Continuar conectado").
func can_resume() -> bool:
	return _account_api.can_resume()


func resume_session() -> Dictionary:
	return await _account_api.resume()


## Creates the account and its first character in one step.  Nothing is
## saved on the server if any part fails (for example a taken name).
func register(email: String, password: String, character_name: String, class_id: String = "knight", server_id: int = 0, stay_signed_in: bool = false) -> Dictionary:
	return await _account_api.register(email, password, character_name, class_id, server_id, stay_signed_in)


## Asks the server to e-mail a 6-digit code.  The answer is the same
## whether or not the address has an account.
func forgot_password(email: String) -> Dictionary:
	return await _account_api.forgot_password(email)


## Sets a new password with the code from the e-mail.
func reset_password(email: String, code: String, new_password: String) -> Dictionary:
	return await _account_api.reset_password(email, code, new_password)


## Worlds the player can pick when creating a character.
func list_servers() -> Dictionary:
	return await _account_api.list_servers()


## Creates another character on the logged-in account.
func create_player(character_name: String, class_id: String, server_id: int = 0) -> Dictionary:
	return await _account_api.create_player(character_name, class_id, server_id)


## The game class for a character from the server, by its vocation.
func class_for_player(player: Dictionary) -> String:
	return await _account_api.class_for_player(player)


## Makes this the character being played. The save of the one before is sent
## first and its connection to the town closed, so nothing of it lands here.
func select_player(player: Dictionary) -> void:
	_leave_active_player()
	active_player = player
	worn_outfit = str(player.get("outfitName", ""))
	_town_api.ask_ahead()


## The player signs out, so this device forgets the account too.
func logout() -> void:
	_account_api.forget_device()
	_end_session()


func _end_session() -> void:
	_leave_active_player()
	token = ""
	user = {}


## The server no longer takes this token: back to the login screen, which
## says why.
func expire_session() -> void:
	if not is_logged_in():
		return
	# The device is not forgotten: the login screen tries to come back with it.
	_end_session()
	session_ended = true
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(LOGIN_SCENE)


func _leave_active_player() -> void:
	if not _save_timer.is_stopped():
		_save_timer.stop()
		push_state_now()
	NetworkManager.leave()
	_items_api.forget_queue()
	_town_api.forget()
	_character_turn += 1
	active_player = {}
	save_synced = false
	stage_run = {}
	danger_unlocked = {}
	current_danger = 0
	owned_outfits = ["aventureiro"]
	worn_outfit = ""
	gold_wallet = {}
	set_bank({})
	roulette = {}
	forge_rules = {}
	wear_rules = {}
	enchantment_rules = {}
	set_forge({})
	set_wear({})
	set_enchantments({})
	set_idle_training({})
	set_stamina({})
	set_daily_boss({})
	# The bag of who left must not show for who comes next.
	items_changed.emit({"bag": []})
	set_gems(-1)
	set_gold(-1)


# --- Characters -------------------------------------------------------------

var _character_api := CharacterApi.new(self)


func list_players() -> Dictionary:
	return await _character_api.list_players()


## Loads the server save into the game, or uploads the local one if the
## server has none yet.
func sync_active_player(class_id: String = "") -> Dictionary:
	return await _character_api.sync_active_player(class_id)


## The server is what grows a character's level: the game always shows the server's.
func apply_server_level(level: int, experience: int) -> void:
	_character_api.apply_server_level(level, experience)


## Asks the server to start timing a stage run. The server keeps the clock,
## so a run only counts if it was started here first.
func start_stage_run(stage_id: String) -> Dictionary:
	return await _character_api.start_stage_run(stage_id)


## Starts a run for the stage whose scene is open, if it is one.
func start_stage_run_for_scene(scene_path: String) -> void:
	await _character_api.start_stage_run_for_scene(scene_path)


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared and the kills.
func report_stage_run(stage_id: String, cleared: bool, kills: int = 0) -> Dictionary:
	return await _character_api.report_stage_run(stage_id, cleared, kills)


## Sends the save now instead of waiting for the pause after the last change.
func push_state_now() -> Dictionary:
	return await _character_api.push_state_now()


# --- Entering the town -----------------------------------------------------

var _town_api := TownApi.new(self)


## Reads in one call everything the town shows: the wallets, the bag, the
## forge, the training, the stamina, the day's boss and the rest.
func refresh_town() -> void:
	await _town_api.refresh_town()


## Stores the server's answer; public so tests can feed it.
func set_town(data: Dictionary) -> void:
	_town_api.set_town(data)


# --- Creature of the day ---------------------------------------------------

var _daily_content_api := DailyContentApi.new(self)


## Asks the server for today's creature; needs no login. Keeps the last answer
## when the server can't be reached.
func refresh_daily_creature() -> Dictionary:
	return await _daily_content_api.refresh_daily_creature()


## Stores the server's answer; public so tests can feed it.
func set_daily_creature(data: Dictionary) -> void:
	_daily_content_api.set_daily_creature(data)


## How much more experience a monster of this family leaves today (1 = normal).
func daily_experience_multiplier(family: String) -> float:
	return _daily_content_api.daily_experience_multiplier(family)


## Asks the server which timed events run now and which come next; needs no
## login. Keeps the last answer when the server can't be reached.
func refresh_timed_events() -> Dictionary:
	return await _daily_content_api.refresh_timed_events()


## Stores the server's answer; public so tests can feed it.
func set_timed_events(data: Dictionary) -> void:
	_daily_content_api.set_timed_events(data)


## One line for the town banner: the running event, else the next one.
func timed_event_text(events: Dictionary) -> String:
	return _daily_content_api.timed_event_text(events)


## Reads which stage boss pays a bonus today for the active character.
func refresh_daily_boss() -> Dictionary:
	return await _daily_content_api.refresh_daily_boss()


## Stores the server's answer; public so tests can feed it.
func set_daily_boss(data: Dictionary) -> void:
	_daily_content_api.set_daily_boss(data)


## The id of today's boss stage, or "" when there is none or it was already paid.
func daily_boss_stage_id() -> String:
	return _daily_content_api.daily_boss_stage_id()


# --- Forge -------------------------------------------------------------------

var _forge_api := ForgeApi.new(self)


## Reads how far the active character forged each item.
func refresh_forge() -> Dictionary:
	return await _forge_api.refresh_forge()


## One try at the next tier; the server rolls and takes the gems.
func forge_item(item_key: String) -> Dictionary:
	return await _forge_api.forge_item(item_key)


## Stores the server's answer; public so tests can feed it.
func set_forge(data: Dictionary) -> void:
	_forge_api.set_forge(data)


func dismantle_item(index: int, item_key: String, quantity: int) -> Dictionary:
	return await _forge_api.dismantle_item(index, item_key, quantity)


func forge_tier(item_key: String) -> int:
	return _forge_api.forge_tier(item_key)


## What the item's forged tier adds to one of its numbers (attack, defense, armor).
func forge_bonus(item_key: String, base: int) -> int:
	return _forge_api.forge_bonus(item_key, base)


func forge_bonus_at(tier: int, base: int) -> int:
	return _forge_api.forge_bonus_at(tier, base)


## Gives the worn piece of an item at the highest tier the next rarity.
func raise_rarity(item_key: String) -> Dictionary:
	return await _forge_api.raise_rarity(item_key)


# --- Guilds, ranking and market --------------------------------------------
# The calls live in autoload/api/; these keep the names the game uses.
## The market's numbers; replaced by what the server sends.
var market_rules := {"maxListings": 10, "minPrice": 2, "maxPrice": 1000000, "maxQuantity": 100, "feePercent": 5, "days": 7}
var _guild_api := GuildApi.new(self)
var _ranking_api := RankingApi.new(self)
var _feedback_api := FeedbackApi.new(self)
var _bans_api := BansApi.new(self)
var _market_api := MarketApi.new(self)


func guild_info() -> Dictionary:
	return await _guild_api.guild_info()


func list_guilds(search: String = "") -> Dictionary:
	return await _guild_api.list_guilds(search)


func create_guild(guild_name: String, description: String) -> Dictionary:
	return await _guild_api.create_guild(guild_name, description)


func request_guild(guild_id: int) -> Dictionary:
	return await _guild_api.request_guild(guild_id)


func cancel_guild_request() -> Dictionary:
	return await _guild_api.cancel_guild_request()


func answer_guild_request(request_id: int, accept: bool) -> Dictionary:
	return await _guild_api.answer_guild_request(request_id, accept)


func leave_guild() -> Dictionary:
	return await _guild_api.leave_guild()


func remove_guild_member(member_id: int) -> Dictionary:
	return await _guild_api.remove_guild_member(member_id)


## Characters by level in one level range ("todos", "1-9", "10-29", "30-49", "50-100"...).
func ranking(bracket: String = "todos", page_size: int = 30) -> Dictionary:
	return await _ranking_api.ranking(bracket, page_size)


## Sends what the player wrote about the game ("suggestion", "bug" or "praise").
func send_feedback(kind: String, message: String) -> Dictionary:
	return await _feedback_api.send_feedback(kind, message)


## Who is banned, for a GM: {items: [{userId, characters, until, reason, addressUntil}]}.
func bans() -> Dictionary:
	return await _bans_api.bans()


func ban(character: String, days: int, reason: String, close_address: bool) -> Dictionary:
	return await _bans_api.ban(character, days, reason, close_address)


func lift_ban(user_id: int) -> Dictionary:
	return await _bans_api.lift_ban(user_id)


## The account's loyalty: days played, level, title and stage experience bonus.
func loyalty() -> Dictionary:
	return await _ranking_api.loyalty()


## The ranked duel table of this season (the game's calendar month).
func duel_table() -> Dictionary:
	return await _ranking_api.duel_table()


## The active character's place this season, duels left today and latest duels.
func my_duels() -> Dictionary:
	return await _ranking_api.my_duels()


## Where the active character stands in their own level range and overall.
func my_ranking() -> Dictionary:
	return await _ranking_api.my_ranking()


## Offers on sale by everyone, newest first.
func market_offers(search: String = "", type: String = "", vocation: String = "") -> Dictionary:
	return await _market_api.market_offers(search, type, vocation)


## The active character's own offers, including the ones that are no longer on sale.
func my_market() -> Dictionary:
	return await _market_api.my_market()


## Puts an offer on the market, priced in "gold" or "gems" as the seller picks.
## `index` is the place in the bag of a piece of equipment.
func market_sell(item_key: String, quantity: int, price: int, currency: String = "gold", index: int = -1) -> Dictionary:
	return await _market_api.market_sell(item_key, quantity, price, currency, index)


func market_buy(listing_id: int) -> Dictionary:
	return await _market_api.market_buy(listing_id)


func market_cancel(listing_id: int) -> Dictionary:
	return await _market_api.market_cancel(listing_id)


## What the seller receives for an offer at this price.
func market_payout(price: int) -> int:
	return _market_api.market_payout(price)


# --- Outfits -----------------------------------------------------------------

var _outfits_api := OutfitsApi.new(self)


func refresh_outfits() -> Dictionary:
	return await _outfits_api.refresh_outfits()


## Buys an outfit with gems (once) and puts it on.
func buy_outfit(key: String) -> Dictionary:
	return await _outfits_api.buy_outfit(key)


## Puts on an outfit the character owns.
func wear_outfit(key: String) -> Dictionary:
	return await _outfits_api.wear_outfit(key)


## Stores the server's answer; public so tests can feed it.
func set_outfits(data: Dictionary) -> void:
	_outfits_api.set_outfits(data)


# --- Wear and repair ---------------------------------------------------------

var _wear_api := WearApi.new(self)


func refresh_wear() -> Dictionary:
	return await _wear_api.refresh_wear()


## Repairs one item, or everything worn down when `item_key` is empty.
func repair(item_key: String = "") -> Dictionary:
	return await _wear_api.repair(item_key)


## Stores the server's answer; public so tests can feed it.
func set_wear(data: Dictionary) -> void:
	_wear_api.set_wear(data)


## Takes in what a finished hunt or invasion spent of the gear.
func apply_gear(gear: Variant) -> void:
	_wear_api.apply_gear(gear)


func uses_left(item_key: String) -> int:
	return _wear_api.uses_left(item_key)


func is_broken(item_key: String) -> bool:
	return _wear_api.is_broken(item_key)


func repair_cost(item_key: String) -> int:
	return _wear_api.repair_cost(item_key)


# --- Enchantments ------------------------------------------------------------

var _enchantments_api := EnchantmentsApi.new(self)


func refresh_enchantments() -> Dictionary:
	return await _enchantments_api.refresh_enchantments()


## Puts or renews an enchantment on the worn weapon or armor. The server reads
## the worn item and the materials from the bag it keeps, takes the gold and the
## materials, and sends the bag back.
func enchant(kind: String) -> Dictionary:
	return await _enchantments_api.enchant(kind)


## Stores the server's answer; public so tests can feed it.
func set_enchantments(data: Dictionary) -> void:
	_enchantments_api.set_enchantments(data)


## The item an enchantment is on; "" when none.
func enchantment_item(kind: String) -> String:
	return _enchantments_api.enchantment_item(kind)


## Uses left of one enchantment; 0 when it is not running.
func enchantment_uses_left(kind: String) -> int:
	return _enchantments_api.enchantment_uses_left(kind)


func enchantment_title(kind: String) -> String:
	return _enchantments_api.enchantment_title(kind)


func enchantments_using(item_key: String) -> Array[String]:
	return _enchantments_api.enchantments_using(item_key)


## What the running enchantments add: damage_percent, defense, max_health and "stage".
func enchantment_bonuses() -> Dictionary:
	return _enchantments_api.enchantment_bonuses()


# --- What each level opens ----------------------------------------------------

var _unlocks_api := UnlocksApi.new(self)


## Stores the server's levels; public so tests can feed it.
func set_unlocks(data: Variant) -> void:
	_unlocks_api.set_unlocks(data)


func unlock_level(what: String) -> int:
	return _unlocks_api.level_for(what)


func is_unlocked(what: String) -> bool:
	return _unlocks_api.is_unlocked(what)


## Why this is still closed to the active character, or empty when it is open.
func locked_text(what: String) -> String:
	return _unlocks_api.locked_text(what)


# --- Offline training and hunting ---------------------------------------------

var _idle_training_api := IdleTrainingApi.new(self)


## Leaves to hunt offline in this stage; without one, to train.
func start_idle_training(stage_id: String = "") -> Dictionary:
	return await _idle_training_api.start_idle_training(stage_id)


## Comes back to town; the server gives what was earned.
func claim_idle_training() -> Dictionary:
	return await _idle_training_api.claim_idle_training()


## Stores the server's answer; public so tests can feed it.
func set_idle_training(data: Dictionary) -> void:
	_idle_training_api.set_idle_training(data)


## Training or hunting offline: the character is not in town.
func is_away() -> bool:
	return _idle_training_api.is_away()


## The stage of the offline hunt; empty while training.
func offline_stage() -> String:
	return _idle_training_api.offline_stage()


func offline_seconds() -> float:
	return _idle_training_api.offline_seconds()


## {experience, gold} earned offline by now; the server decides what is paid.
func offline_gains() -> Dictionary:
	return _idle_training_api.offline_gains()


func offline_rule(key: String) -> float:
	return _idle_training_api.rule(key)


# --- Stamina -----------------------------------------------------------------

var _stamina_api := StaminaApi.new(self)


## Stores the server's answer; public so tests can feed it.
func set_stamina(data: Variant) -> void:
	_stamina_api.set_stamina(data)


func stamina_points() -> int:
	return _stamina_api.points()


func stamina_max() -> int:
	return _stamina_api.most()


## Seconds until the next point; 0 when full.
func stamina_next_in() -> int:
	return _stamina_api.next_in()


## `use` is one of the names in StaminaApi.
func stamina_cost(use: String) -> int:
	return _stamina_api.cost(use)


func has_stamina(use: String) -> bool:
	return _stamina_api.has_enough(use)


# --- Danger levels ---------------------------------------------------------

var _danger_api := DangerApi.new(self)


## What every stage's monsters and boss drop, for the item catalogue.
func stage_drops() -> Dictionary:
	return await request("GET", "/stages/drops", null, false)


## What a stage pays and can drop, for the portal's info window.
func stage_info(stage_id: String) -> Dictionary:
	return await request("GET", "/stages/%s/info" % stage_id.uri_encode(), null, false)


## Stores the server's answer; public so tests can feed it.
func set_danger_levels(data: Dictionary) -> void:
	_danger_api.set_danger_levels(data)


func danger_unlocked_for(stage_id: String) -> int:
	return _danger_api.danger_unlocked_for(stage_id)


func danger_health_multiplier() -> float:
	return _danger_api.danger_health_multiplier()


func danger_damage_multiplier() -> float:
	return _danger_api.danger_damage_multiplier()


func danger_experience_multiplier() -> float:
	return _danger_api.danger_experience_multiplier()


# --- Gems -------------------------------------------------------------------
# Only the server adds or takes gems; the game just shows the count.

var _wallet_api := WalletApi.new(self)
var _bank_api := BankApi.new(self)


func refresh_bank() -> Dictionary:
	return await _bank_api.refresh_bank()


func bank_deposit(amount: int) -> Dictionary:
	return await _bank_api.deposit(amount)


func bank_withdraw(amount: int) -> Dictionary:
	return await _bank_api.withdraw(amount)


## Stores the server's answer; public so tests can feed it.
func set_bank(data: Dictionary) -> void:
	_bank_api.set_bank(data)


func refresh_chests() -> Dictionary:
	return await _bank_api.refresh_chests()


## Spends one key of the banker's chest ("wood", "iron", "bronze", "silver", "gold" or "platinum").
func open_chest(chest: String) -> Dictionary:
	return await _bank_api.open_chest(chest)


var _roulette_api := RouletteApi.new(self)


func refresh_roulette() -> Dictionary:
	return await _roulette_api.refresh()


## Pays for one spin of a wheel ("simple", "grand" or "royal").
func spin_roulette(wheel: String) -> Dictionary:
	return await _roulette_api.spin(wheel)


func refresh_gems() -> Dictionary:
	return await _wallet_api.refresh_gems()


## The active character's three tasks for today, drawn by the server.
func daily_tasks() -> Dictionary:
	return await _wallet_api.daily_tasks()


## Collects a finished task; the server pays the gems once.
func claim_daily_task(task_key: String) -> Dictionary:
	return await _wallet_api.claim_daily_task(task_key)


## Pays the revive in the stage being played: through the world server, or
## through the run opened with the stage if the connection dropped.
func revive_in_stage() -> Dictionary:
	return await _wallet_api.revive_in_stage()


## Stores the gems and the revive's price; public so tests can feed it.
func set_gem_wallet(data: Dictionary) -> void:
	_wallet_api.set_gem_wallet(data)


func refresh_gold() -> Dictionary:
	return await _wallet_api.refresh_gold()


## Stores the wallet answer; public so tests can feed it.
func set_gold_wallet(data: Dictionary) -> void:
	_wallet_api.set_gold_wallet(data)


func daily_gold_taken() -> bool:
	return _wallet_api.daily_gold_taken()


func claim_daily_gold() -> Dictionary:
	return await _wallet_api.claim_daily_gold()


## Buys from a merchant ("" is the town market); the server takes the gold.
func shop_buy(merchant: String, item_key: String, quantity: int = 1) -> Dictionary:
	return await _wallet_api.shop_buy(merchant, item_key, quantity)


## Sells to a merchant from the bag the server keeps; the server pays the gold.
func shop_sell(item_key: String, quantity: int = 1, index: int = -1) -> Dictionary:
	return await _wallet_api.shop_sell(item_key, quantity, index)


func set_gems(value: int) -> void:
	if value == gems:
		return
	gems = value
	gems_changed.emit(gems)


# --- Gold -------------------------------------------------------------------
# Gold lives on the server (home_player.balance). The game shows it and asks the
# server for every change: merchant purchases and sales, the daily prize, the
# forge, enchantments and guild founding.

func set_gold(value: int) -> void:
	if value == gold:
		return
	gold = value
	gold_changed.emit(gold)


# --- Bag and gear (kept by the server) -------------------------------------

var _items_api := ItemsApi.new(self)


## Reads the bag and the worn items the server keeps.
func refresh_items() -> Dictionary:
	return await _items_api.refresh_items()


## Hands the server's bag to the game. Ignored while changes made here are
## still on their way, so a late answer never undoes them; the last answer wins.
func apply_items(view: Variant) -> void:
	_items_api.apply_items(view)


## Sends one bag change ("equip", "unequip", "move", "use" or "discard"). Changes
## go out one at a time in order. When the server refuses one, the game takes
## the server's bag again.
func items_action(action: String, body: Dictionary) -> void:
	await _items_api.items_action(action, body)


## Waits until no bag change is on its way to the server.
func items_idle() -> void:
	await _items_api.items_idle()


# --- Low level --------------------------------------------------------------

func request(method: String, path: String, body: Variant = null, with_auth: bool = true) -> Dictionary:
	var auth := token if with_auth and is_logged_in() else ""
	var result: Dictionary = await ApiHttp.send(self, base_url.trim_suffix("/") + path, method, body, auth, TIMEOUT_SECONDS)
	offline = int(result.get("status", 0)) == 0
	if int(result.get("status", 0)) == 401 and not auth.is_empty() and auth == token:
		expire_session()
	return result


## A call about the active character: path comes after /players/:id. Without a
## character it answers offline_message and nothing is sent.
func player_request(method: String, path: String, body: Variant = null, offline_message: String = "Offline") -> Dictionary:
	if not has_active_player():
		return fail(0, offline_message)
	var played := _character_turn
	var result: Dictionary = await request(method, "/players/%d%s" % [int(active_player.id), path], body)
	# A late answer about the character left behind must not touch this one.
	return result if played == _character_turn else fail(0, ErrorText.GENERIC, OTHER_CHARACTER)


func apply_session(result: Dictionary) -> void:
	if result.ok and result.data is Dictionary:
		token = str(result.data.get("token", ""))
		user = result.data.get("user", {})


## Sends a while after the first change, so steady changes still get through.
func _on_local_save() -> void:
	if has_active_player() and save_synced and _save_timer.is_stopped():
		_save_timer.start(SAVE_DEBOUNCE_SECONDS)


func retry_save_later() -> void:
	if has_active_player() and _save_timer.is_stopped():
		_save_timer.start(SAVE_RETRY_SECONDS)


func fail(status: int, message: String, code: String = "") -> Dictionary:
	return ApiHttp.fail(status, message, code)


func _load_config() -> void:
	# The address can be changed without rebuilding the game by editing
	# user://api.cfg:  [api]  base_url="https://minha-api.exemplo.com"
	var from_settings := str(ProjectSettings.get_setting("tibia/api/base_url", ""))
	if not from_settings.is_empty():
		base_url = from_settings
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var chosen := str(cfg.get_value("api", "base_url", base_url))
		if is_safe_url(chosen):
			base_url = chosen
		else:
			push_warning("O endereço em api.cfg precisa ser https (ou deste computador).")


## The password and the token travel in the calls, so only https will do,
## except for a server on this computer.
static func is_safe_url(url: String) -> bool:
	if url.begins_with("https://"):
		return true
	var host := url.trim_prefix("http://").get_slice("/", 0).get_slice(":", 0)
	return url.begins_with("http://") and host in ["localhost", "127.0.0.1"]
