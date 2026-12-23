extends Node
## The online world, through the game server (tibia-back-end, path /ws).
##
## Every player connects to the same server on the internet with the token
## from the login screen. The server owns the town: it says where everyone is,
## checks each step against the walking speed, relays chat and measures how
## long a stage run took. The game is only played online: without a connection
## the town waits for it to come back and no stage opens.

signal status_changed(text: String)
signal players_changed
## channel is "global" (the room you are in) or "guild" (your guild, anywhere).
signal chat_received(channel: String, player_name: String, text: String)
## The server said which guild this character is in (empty: none).
signal guild_changed(guild_name: String)
## The server moved the local player (welcome, a step it refused, leaving a stage).
signal position_corrected(pos: Vector2)
signal server_error(message: String)
signal stage_recorded(result: Dictionary)
## The server's gem count for this character changed.
signal gems_updated(gems: int)
## The world invasion as the server sees it: see ServerMessages.raid().
signal raid_changed(view: Dictionary)
signal raid_started(count: int)
signal raid_ended(won: bool)
signal raid_rewarded(gold: int, gems: int, gear: Dictionary)
## In the arena of the invasion's boss: where it is and its life, {pos, hp, max}.
signal raid_boss_changed(state: Dictionary)
## The connection fell in there.
signal raid_arena_lost
## Hits of everyone in the room on the invasion: [{by, on}], the player and the monster.
signal raid_blows_seen(blows: Array[Dictionary])
## Ranked duels: an invite came in, ours went out, an answer or a result arrived.
signal duel_invited(from_id: int, from_name: String, level: int, seconds: float, live: bool)
signal duel_sent(to_id: int, to_name: String)
signal duel_declined(by_id: int, by_name: String, reason: String)
signal duel_cancelled(from_id: int)
signal duel_finished(duel: Dictionary)
## The live arena: see the dictionaries of ServerMessages.arena*().
signal arena_waiting_changed(waiting: bool)
signal arena_started
signal arena_state_changed(state: Dictionary)
signal arena_cast_seen(cast: Dictionary)
signal arena_life_changed(change: Dictionary)
signal arena_ended(end: Dictionary)
## Someone in the room, or this character, put on another outfit.
signal outfit_changed(player_id: int, outfit: String)

const SEND_RATE := 10.0
## Chat lines kept in memory.
const CHAT_LOG_LIMIT := 100
const RECONNECT_SECONDS := 3.0
const ONLINE_TEXT := "Conectado ao mundo"
const OFFLINE_TEXT := "Sem conexão com o servidor. Espere reconectar."
const REPLY_SECONDS := 8.0
## A connection that has not welcomed us by then is dropped and tried again.
const CONNECT_SECONDS := 25.0
const HEARTBEAT_SECONDS := 20.0
## Closing codes after which reconnecting would not help.
const FINAL_CLOSE_CODES := [4003, 4009]
## Seconds a ranked duel invite stays open (the server's own number).
const DUEL_INVITE_SECONDS := 20.0

## Closing code for a token the server no longer takes.
const UNAUTHORIZED_CLOSE_CODE := 4001
## Errors that say nothing about the question waiting for an answer.
const UNRELATED_ERRORS := ["CHAT_TOO_FAST", "NO_GUILD", "BAD_MESSAGE", "DUEL_EXPIRED", "DUEL_NOT_FREE", "DUEL_SELF",
	"DUEL_LEVEL_RANGE", "DUEL_DAILY_LIMIT", "DUEL_OPPONENT_LIMIT", "DUEL_PAIR_LIMIT", "DUELS_CLOSED"]

## server player id -> {name, vocation, level, pos (Vector2), anim, time}
var remote_players: Dictionary = {}
var local_name := "Aventureiro"
var local_vocation := "knight"
## Stage the server has us in, or empty while in town.
var in_stage := ""
## What this hunt will drop, as the server rolled it on entry: {drops, boss}.
var stage_loot: Dictionary = {}
## Messages heard in this session, oldest first: {channel, name, text}.
var chat_log: Array = []
## The last invasion state from the server; empty when none is running.
var raid_view: Dictionary = {}
## The arena of the invasion's boss as the server opened it; empty outside it.
var raid_arena: Dictionary = {}
## The end of the invasion whose boss this character already paid to face.
var _raid_paid_until := 0.0
## The character's guild, as the server says; empty while it has none.
var guild_name := ""
## The live fight this character is in, as the server opened it; empty outside the arena.
var arena: Dictionary = {}
## In the queue for an opponent.
var arena_waiting := false

var _ws: WebSocketPeer = null
var _welcomed := false
var _hello_sent := false
var _want_online := false
var _reconnect_in := -1.0
var _status := "Desconectado"
var _last_sent := {}
var _connecting_for := 0.0
## What _ask() waits for ("stage", "revive" or "raid_arena"), and the answer once it comes.
var _asking := ""
var _answer: Dictionary = {}
## Message type ("t") -> who takes care of it. A new message of the server
## needs one line here and its function in the section below.
var _handlers: Dictionary = {
	"welcome": _on_welcome,
	"joined": _on_joined,
	"left": _on_left,
	"state": _on_state,
	"correction": _on_correction,
	"outfit": _on_outfit,
	"chat": _on_chat,
	"system": _on_system,
	"guild": _on_guild,
	"stage_entered": _on_stage_entered,
	"stage_left": _on_stage_left,
	"stage_recorded": _on_stage_recorded,
	"revived": _on_revived,
	"raid_state": _on_raid_state,
	"raid_start": _on_raid_start,
	"raid_end": _on_raid_end,
	"raid_reward": _on_raid_reward,
	"raid_arena_entered": _on_raid_arena_entered,
	"raid_boss": _on_raid_boss,
	"raid_blows": _on_raid_blows,
	"duel_invited": _on_duel_invited,
	"duel_sent": _on_duel_sent,
	"duel_declined": _on_duel_declined,
	"duel_cancel": _on_duel_cancel,
	"duel_result": _on_duel_result,
	"arena_waiting": _on_arena_waiting,
	"arena_start": _on_arena_start,
	"arena_state": _on_arena_state,
	"arena_cast": _on_arena_cast,
	"arena_hit": _on_arena_hit,
	"arena_heal": _on_arena_heal,
	"arena_end": _on_arena_end,
	"error": _on_error,
}


func _ready() -> void:
	# Keep talking to the server while a menu pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_online() -> bool:
	return _ws != null and _welcomed


func is_connecting() -> bool:
	return _ws != null and not _welcomed


func status_text() -> String:
	return _status


func player_count() -> int:
	return remote_players.size() + 1


## Address of the game server, taken from the API address.
func server_url() -> String:
	var base: String = str(ApiClient.base_url).strip_edges().trim_suffix("/")
	if base.begins_with("https://"):
		base = "wss://" + base.substr(8)
	elif base.begins_with("http://"):
		base = "ws://" + base.substr(7)
	return base + "/ws"


## Connects to the online world. Returns an empty string or why it can't.
func connect_online() -> String:
	if not ApiClient.is_logged_in() or not ApiClient.has_active_player():
		return "Entre com sua conta e escolha um personagem para jogar online."
	_want_online = true
	_reconnect_in = -1.0
	return _open()


func leave() -> void:
	_want_online = false
	_reconnect_in = -1.0
	_close()
	chat_log.clear()
	stage_loot = {}
	guild_name = ""
	if not raid_view.is_empty():
		_set_raid({})
	_set_status("Desconectado")


func _open() -> String:
	_close()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 256 * 1024
	_ws.heartbeat_interval = HEARTBEAT_SECONDS
	_connecting_for = 0.0
	var err := _ws.connect_to_url(server_url())
	if err != OK:
		_ws = null
		_reconnect_in = RECONNECT_SECONDS
		_set_status("Reconectando...")
		return "Não foi possível falar com o servidor (erro %d)." % err
	_set_status("Conectando ao mundo")
	return ""


func _close() -> void:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close(1000, "bye")
	_ws = null
	_welcomed = false
	_hello_sent = false
	_last_sent = {}
	in_stage = ""
	_set_arena_waiting(false)
	if not arena.is_empty():
		arena = {}
		arena_ended.emit({"lost": true})
	if not raid_arena.is_empty():
		raid_arena = {}
		raid_arena_lost.emit()
	if not remote_players.is_empty():
		remote_players.clear()
		players_changed.emit()


func _set_status(text: String) -> void:
	_status = text
	status_changed.emit(text)


func _process(delta: float) -> void:
	if _ws == null:
		if _want_online and _reconnect_in >= 0.0:
			_reconnect_in -= delta
			if _reconnect_in < 0.0:
				_open()
		return
	if not _welcomed:
		_connecting_for += delta
		if _connecting_for > CONNECT_SECONDS:
			_on_connection_closed(-1)
			return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_say_hello()
			_read_packets()
		WebSocketPeer.STATE_CLOSED:
			_on_connection_closed(_ws.get_close_code())


## The first message of a connection says who we are.
func _say_hello() -> void:
	if _hello_sent:
		return
	_hello_sent = true
	_send({"t": "hello", "token": ApiClient.token, "playerId": int(ApiClient.active_player.get("id", 0))})


func _read_packets() -> void:
	# A message can close the connection, so _ws is checked every time.
	while _ws != null and _ws.get_available_packet_count() > 0:
		var parsed: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if parsed is Dictionary:
			_handle(parsed)


func _on_connection_closed(code: int) -> void:
	_close()
	if not raid_view.is_empty():
		_set_raid({})
	if code == UNAUTHORIZED_CLOSE_CODE:
		_want_online = false
		_set_status("Desconectado")
		ApiClient.expire_session()
		return
	if code in FINAL_CLOSE_CODES:
		_want_online = false
	if _want_online:
		_reconnect_in = RECONNECT_SECONDS
		_set_status("Reconectando...")
	else:
		_set_status("Desconectado")


# ------------------------------------------------------- messages of the server
func _handle(message: Dictionary) -> void:
	var handler: Callable = _handlers.get(str(message.get("t", "")), Callable())
	if handler.is_valid():
		handler.call(message)


# Players in the room

func _on_welcome(message: Dictionary) -> void:
	_welcomed = true
	remote_players.clear()
	for player in message.get("players", []):
		_put(player)
	players_changed.emit()
	position_corrected.emit(ServerMessages.position(message.get("you", {})))
	_set_status(ONLINE_TEXT)


func _on_joined(message: Dictionary) -> void:
	_put(message.get("player", {}))
	players_changed.emit()
	_set_status(ONLINE_TEXT)


func _on_left(message: Dictionary) -> void:
	if remote_players.erase(int(message.get("id", 0))):
		players_changed.emit()
		_set_status(ONLINE_TEXT)


## The server always sends the whole room, so this list replaces ours.
func _on_state(message: Dictionary) -> void:
	var seen := {}
	var changed := false
	for player in message.get("players", []):
		seen[int(player.get("id", 0))] = true
		changed = _put(player) or changed
	for id in remote_players.keys():
		if not seen.has(id):
			remote_players.erase(id)
			changed = true
	if changed:
		players_changed.emit()


func _on_correction(message: Dictionary) -> void:
	position_corrected.emit(ServerMessages.position(message))


func _on_outfit(message: Dictionary) -> void:
	var id := int(message.get("id", 0))
	var outfit := ServerMessages.text(message, "outfit", ServerMessages.OUTFIT_LIMIT)
	if remote_players.has(id):
		remote_players[id]["outfit"] = outfit
	outfit_changed.emit(id, outfit)


## Returns true when the player was not in the room yet.
func _put(player: Dictionary) -> bool:
	var id := int(player.get("id", 0))
	if id <= 0:
		return false
	var is_new := not remote_players.has(id)
	remote_players[id] = ServerMessages.remote_player(player)
	return is_new


# Chat and guild

func _on_chat(message: Dictionary) -> void:
	var line := ServerMessages.chat_line(message)
	_log_chat(line)
	chat_received.emit(line["channel"], line["name"], line["text"])


func _on_system(message: Dictionary) -> void:
	var notice := {
		"channel": "global",
		"name": "Aviso",
		"text": ServerMessages.text(message, "text", ServerMessages.NOTICE_LIMIT),
	}
	_log_chat(notice)
	chat_received.emit(notice["channel"], notice["name"], notice["text"])


func _on_guild(message: Dictionary) -> void:
	guild_name = ServerMessages.guild_name(message)
	guild_changed.emit(guild_name)


func _log_chat(entry: Dictionary) -> void:
	chat_log.append(entry)
	if chat_log.size() > CHAT_LOG_LIMIT:
		chat_log.pop_front()


# Portal and stages

func _on_stage_entered(message: Dictionary) -> void:
	if _asking != "stage":
		# The answer came too late and the player is still in town: undo it.
		_send({"t": "leave_stage"})
		return
	in_stage = str(message.get("stageId", ""))
	stage_loot = message["loot"] if message.get("loot") is Dictionary else {}
	ApiClient.set_stamina(message.get("stamina"))
	_set_raid({})
	remote_players.clear()
	players_changed.emit()
	_reply("stage", {"ok": true})


func _on_stage_left(message: Dictionary) -> void:
	in_stage = ""
	stage_loot = {}
	_last_sent = {}
	position_corrected.emit(ServerMessages.position(message))


## The server's word on a finished stage: gems, gold, level and items.
func _on_stage_recorded(message: Dictionary) -> void:
	if message.has("gems"):
		gems_updated.emit(int(message.get("gems", 0)))
	if message.get("gold") != null:
		ApiClient.set_gold(int(message.get("gold", 0)))
	if message.has("level"):
		ApiClient.apply_server_level(int(message.get("level", 1)), int(message.get("experience", 0)))
	ApiClient.apply_items(message.get("items"))
	ApiClient.apply_gear(message.get("gear"))
	stage_recorded.emit(message)


func _on_revived(message: Dictionary) -> void:
	var gems := int(message.get("gems", 0))
	gems_updated.emit(gems)
	_reply("revive", {"ok": true, "gems": gems})


# World invasion

func _on_raid_state(message: Dictionary) -> void:
	_set_raid(ServerMessages.raid(message))


func _on_raid_start(message: Dictionary) -> void:
	raid_started.emit(clampi(int(message.get("count", 0)), 0, 99))


func _on_raid_end(message: Dictionary) -> void:
	raid_arena = {}
	raid_ended.emit(bool(message.get("won", false)))


func _on_raid_reward(message: Dictionary) -> void:
	if message.get("goldBalance") != null:
		ApiClient.set_gold(int(message.get("goldBalance", 0)))
	if message.get("gemsBalance") != null:
		gems_updated.emit(int(message.get("gemsBalance", 0)))
	var gear: Variant = message.get("gear")
	ApiClient.apply_gear(gear)
	raid_rewarded.emit(maxi(0, int(message.get("gold", 0))), maxi(0, int(message.get("gems", 0))), gear if gear is Dictionary else {})


func _on_raid_arena_entered(message: Dictionary) -> void:
	ApiClient.set_stamina(message.get("stamina"))
	var opened := ServerMessages.raid_arena(message)
	if _asking != "raid_arena" or opened.is_empty():
		# The answer came too late and the player is still in town: walk back out.
		_send({"t": "raid_arena_leave"})
		return
	raid_arena = opened
	_raid_paid_until = opened["endsAt"]
	_last_sent = {}
	_set_raid({})
	_reply("raid_arena", {"ok": true})


func _on_raid_boss(message: Dictionary) -> void:
	if not raid_arena.is_empty():
		raid_boss_changed.emit(ServerMessages.raid_life(message))


func _on_raid_blows(message: Dictionary) -> void:
	raid_blows_seen.emit(ServerMessages.raid_blows(message))


func _set_raid(view: Dictionary) -> void:
	raid_view = view if bool(view.get("active", false)) else {}
	raid_changed.emit(raid_view)


# Duels

func _on_duel_invited(message: Dictionary) -> void:
	duel_invited.emit(int(message.get("from", 0)), ServerMessages.text(message, "name"), int(message.get("level", 1)), DUEL_INVITE_SECONDS, bool(message.get("arena", false)))


func _on_duel_sent(message: Dictionary) -> void:
	duel_sent.emit(int(message.get("to", 0)), ServerMessages.text(message, "name"))


func _on_duel_declined(message: Dictionary) -> void:
	duel_declined.emit(int(message.get("by", 0)), ServerMessages.text(message, "name"), ServerMessages.text(message, "reason", ServerMessages.REASON_LIMIT))


func _on_duel_cancel(message: Dictionary) -> void:
	duel_cancelled.emit(int(message.get("from", 0)))


func _on_duel_result(message: Dictionary) -> void:
	var duel: Variant = message.get("duel")
	if not (duel is Dictionary):
		return
	_take_duel_gold(duel)
	duel_finished.emit(duel)


## The winner's gold, as the server left it.
func _take_duel_gold(duel: Dictionary) -> void:
	var own := int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
	if duel.get("goldBalance") != null and own > 0 and int(duel.get("winnerId", 0)) == own:
		ApiClient.set_gold(int(duel.get("goldBalance", 0)))


# The live arena

func _on_arena_waiting(message: Dictionary) -> void:
	_set_arena_waiting(bool(message.get("waiting", false)))


func _set_arena_waiting(waiting: bool) -> void:
	if waiting != arena_waiting:
		arena_waiting = waiting
		arena_waiting_changed.emit(waiting)


func _on_arena_start(message: Dictionary) -> void:
	var opened := ServerMessages.arena(message)
	if opened.is_empty():
		_send({"t": "arena_leave"})
		return
	arena = opened
	_last_sent = {}
	_set_arena_waiting(false)
	_set_raid({})
	remote_players.clear()
	players_changed.emit()
	arena_started.emit()


func _on_arena_state(message: Dictionary) -> void:
	if not arena.is_empty():
		arena_state_changed.emit(ServerMessages.arena_state(message, arena))


func _on_arena_cast(message: Dictionary) -> void:
	arena_cast_seen.emit(ServerMessages.arena_cast(message))


func _on_arena_hit(message: Dictionary) -> void:
	arena_life_changed.emit(ServerMessages.arena_life(message, false))


func _on_arena_heal(message: Dictionary) -> void:
	arena_life_changed.emit(ServerMessages.arena_life(message, true))


func _on_arena_end(message: Dictionary) -> void:
	arena = {}
	_last_sent = {}
	if message.get("duel") is Dictionary:
		_take_duel_gold(message["duel"])
	arena_ended.emit(ServerMessages.arena_end(message))


# Errors and answers

func _on_error(message: Dictionary) -> void:
	var code := str(message.get("code", ""))
	var text := ErrorText.of(code)
	if not _asking.is_empty() and _answer.is_empty() and not code in UNRELATED_ERRORS:
		_reply(_asking, {"ok": false, "message": text, "code": code})
		return
	server_error.emit(text)


func _reply(kind: String, answer: Dictionary) -> void:
	if kind == _asking and _answer.is_empty():
		_answer = answer


## Sends a message and waits for its answer: {ok} or {ok: false, message}.
## One question at a time.
func _ask(kind: String, message: Dictionary) -> Dictionary:
	if not _asking.is_empty():
		return {"ok": false, "message": "Espere um instante."}
	_asking = kind
	_answer = {}
	_send(message)
	var waited := 0.0
	while _answer.is_empty() and waited < REPLY_SECONDS and is_online():
		await get_tree().process_frame
		waited += get_process_delta_time()
	_asking = ""
	return _answer if not _answer.is_empty() else {"ok": false, "message": "O servidor não respondeu. Tente de novo."}


# --------------------------------------------------------- messages of the game
func _send(m: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))


## Called by the town a few times a second with the local player's state.
## `anim` is the sprite's animation name, such as "walkright".
func send_state(pos: Vector2, anim: String = "") -> void:
	if not is_online() or not in_stage.is_empty():
		return
	var kind := "walk" if anim.begins_with("walk") else "idle"
	var dir := "down"
	for d in ["down", "up", "left", "right"]:
		if anim.ends_with(d):
			dir = d
	var msg := {"t": "move", "x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1), "dir": dir, "anim": kind}
	if msg == _last_sent:
		return
	_last_sent = msg
	_send(msg)


func send_chat(text: String, channel: String = "global") -> void:
	var clean := text.strip_edges().substr(0, 120)
	if clean.is_empty() or not is_online():
		return
	_send({"t": "chat", "text": clean, "channel": ServerMessages.chat_channel(channel)})


## Messages of one channel, oldest first.
func chat_lines(channel: String) -> Array:
	return chat_log.filter(func(e: Dictionary) -> bool: return str(e.get("channel", "global")) == channel)


## Asks another character in town for a ranked duel: live in the arena, or
## fought by the server.
func send_duel_invite(player_id: int, live: bool = false) -> void:
	if is_online() and in_stage.is_empty() and player_id > 0:
		_send({"t": "duel_invite", "to": player_id, "arena": live})


## Enters or leaves the queue for an opponent of the same level range.
func look_for_opponent(on: bool) -> void:
	if is_online() and in_stage.is_empty():
		_send({"t": "arena_look", "on": on})


## Casts at the opponent; the server decides if the spell is ready and if it hits.
func send_arena_cast(spell: String) -> void:
	if not arena.is_empty():
		_send({"t": "arena_cast", "spell": spell})


## Gives the fight up.
func leave_arena() -> void:
	if not arena.is_empty():
		_send({"t": "arena_leave"})


## Answers a ranked duel invite.
func send_duel_answer(from_id: int, accept: bool) -> void:
	if is_online() and from_id > 0:
		_send({"t": "duel_answer", "from": from_id, "accept": accept})


## A hit on a world-invasion monster. The server decides if it lands and how hard.
func send_raid_hit(invader_id: int) -> void:
	if is_online() and in_stage.is_empty() and invader_id > 0:
		_send({"t": "raid_hit", "id": invader_id})


## Asks to go through the red portal of the invasion. Returns {ok} or {ok: false, message}.
func enter_raid_arena() -> Dictionary:
	if not is_online():
		return {"ok": false, "message": OFFLINE_TEXT}
	return await _ask("raid_arena", {"t": "raid_arena_enter"})


## Stamina the red portal would take now: nothing for who already went through it.
func raid_arena_price() -> int:
	if raid_view.is_empty() or is_equal_approx(_raid_paid_until, raid_view["endsAt"]):
		return 0
	return ApiClient.stamina_cost(StaminaApi.RAID_BOSS)


## Fell or walked out; the portal stays open while the boss stands.
func leave_raid_arena() -> void:
	if not raid_arena.is_empty():
		_send({"t": "raid_arena_leave"})
	raid_arena = {}


## Asks the server to enter a stage. Returns {ok} or {ok: false, message}.
func enter_stage(stage_id: String, danger: int = 0) -> Dictionary:
	if not is_online():
		return {"ok": false, "message": OFFLINE_TEXT}
	return await _ask("stage", {"t": "enter_stage", "stageId": stage_id, "danger": danger})


func leave_stage() -> void:
	if is_online() and not in_stage.is_empty():
		_send({"t": "leave_stage"})
	in_stage = ""


## Pays the revive cost in gems for the stage this session is in.
## The server checks the balance and allows one revive per entry.
func revive() -> Dictionary:
	if not is_online() or in_stage.is_empty():
		return {"ok": false, "message": "Você não está numa fase online."}
	return await _ask("revive", {"t": "revive"})


## Sends the end of a stage run; the server measures the time itself.
## Returns false when there is no online run to report.
func report_stage_result(cleared: bool, kills: int = 0) -> bool:
	if not is_online() or in_stage.is_empty():
		return false
	_send({"t": "stage_result", "cleared": cleared, "kills": maxi(kills, 0)})
	return true
