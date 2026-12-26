extends Node
## Talks to the tibia-back-end API: the address, the session, the character
## being played and the calls everything else goes through. Each subject has its
## own part in autoload/api/, with its calls and what the server last answered:
## ApiClient.forge.upgrade("faca"), ApiClient.wallet.gold.
##
## Every call returns { "ok": bool, "status": int, "data": Variant, "error": String }.
## status 0 means the server could not be reached.  The game plays only
## through the server: the account, the characters and the save all live
## in the remote database, and the local save is just a copy of it.

signal sync_failed(message: String)

const CONFIG_PATH := "user://api.cfg"
const DEFAULT_BASE_URL := "https://tibia-back-end.onrender.com"
const TIMEOUT_SECONDS := 8.0
const LOGIN_SCENE := "res://ui/scenes/LoginScreen.tscn"
## Code of an answer that came after the player picked another character.
const OTHER_CHARACTER := "OTHER_CHARACTER"

var base_url := DEFAULT_BASE_URL
var token := ""
var user: Dictionary = {}
var active_player: Dictionary = {}
## True when the last call could not reach the server.
var offline := false
## The session ended by itself; the login screen tells the player and clears it.
var session_ended := false
## Grows each time another character is picked, to know late answers.
var _character_turn := 0

var account := AccountApi.new(self)
var character := CharacterApi.new(self)
var town := TownApi.new(self)
var stages := StagesApi.new(self)
var danger := DangerApi.new(self)
var stamina := StaminaApi.new(self)
## Offline training and hunting.
var idle := IdleTrainingApi.new(self)
var daily := DailyContentApi.new(self)
var wallet := WalletApi.new(self)
var bank := BankApi.new(self)
var roulette := RouletteApi.new(self)
var items := ItemsApi.new(self)
var forge := ForgeApi.new(self)
var wear := WearApi.new(self)
var enchantments := EnchantmentsApi.new(self)
var outfits := OutfitsApi.new(self)
var market := MarketApi.new(self)
var gem_exchange := GemExchangeApi.new(self)
var vip := VipApi.new(self)
var gem_shop := GemShopApi.new(self)
var bestiary := BestiaryApi.new(self)
var skills := SkillsApi.new(self)
var loot_filter := LootFilterApi.new(self)
var quests := QuestsApi.new(self)
var friends := FriendsApi.new(self)
var guilds := GuildApi.new(self)
var ranking := RankingApi.new(self)
var unlocks := UnlocksApi.new(self)
var updates := UpdatesApi.new(self)
var feedback := FeedbackApi.new(self)
var bans := BansApi.new(self)
## The ones that keep something of the character being played.
var _of_character: Array[ApiPart] = [items, town, character, stages, danger, outfits, wallet, bank, roulette,
	forge, wear, enchantments, idle, stamina, daily, gem_exchange, vip, gem_shop, bestiary, skills, loot_filter, quests, friends]


func _ready() -> void:
	_load_config()
	SaveManager.saved.connect(character.save_later)


# --- Session ----------------------------------------------------------------

func is_logged_in() -> bool:
	return not token.is_empty()


func has_active_player() -> bool:
	return is_logged_in() and active_player.has("id")


## The server says who is a game master (GM): an account that tests the game.
func is_gm() -> bool:
	return has_active_player() and active_player.get("isGm") == true


func apply_session(result: Dictionary) -> void:
	if ApiPart.answered(result):
		token = str(result.data.get("token", ""))
		user = result.data.get("user", {})


## Makes this the character being played. The save of the one before is sent
## first and its connection to the town closed, so nothing of it lands here.
func select_player(player: Dictionary) -> void:
	_leave_active_player()
	active_player = player
	outfits.worn = str(player.get("outfitName", ""))
	town.ask_ahead()


## The player signs out, so this device forgets the account too.
func logout() -> void:
	account.forget_device()
	_end_session()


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


func _end_session() -> void:
	_leave_active_player()
	token = ""
	user = {}


func _leave_active_player() -> void:
	character.flush_save()
	NetworkManager.leave()
	_character_turn += 1
	active_player = {}
	for part in _of_character:
		part.forget()


# --- Calls ------------------------------------------------------------------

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


func fail(status: int, message: String, code: String = "") -> Dictionary:
	return ApiHttp.fail(status, message, code)


## What many answers bring along: the gold, the gems, the dust, the bag and the
## training points as they are now.
func take_balance(data: Dictionary) -> void:
	wallet.set_gold(_balance(data.get("gold"), wallet.gold))
	wallet.set_gems(_balance(data.get("gems"), wallet.gems))
	forge.dust = _balance(data.get("dust"), forge.dust)
	items.apply(data.get("items"))
	skills.take_points(data.get("training"))


## An amount alone or inside {"balance": amount}; what there was when there is none.
static func _balance(raw: Variant, before: int) -> int:
	if raw is Dictionary:
		raw = raw.get("balance")
	return int(raw) if raw is float or raw is int else before


# --- The address -------------------------------------------------------------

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
