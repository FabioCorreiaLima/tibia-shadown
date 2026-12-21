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
## Someone in town is about to go through the portal (only a notice).
signal portal_countdown(player_id: int, player_name: String, stage_id: String, seconds: float)
signal portal_cancelled(player_id: int)
## The world invasion as the server sees it: {active, endsAt, invaders: [{id, x, y, hp, max}]}.
signal raid_changed(view: Dictionary)
signal raid_started(count: int)
signal raid_ended(won: bool)
signal raid_rewarded(gold: int, gems: int)
## Ranked duels: an invite came in, ours went out, an answer or a result arrived.
signal duel_invited(from_id: int, from_name: String, level: int, seconds: float)
signal duel_sent(to_id: int, to_name: String)
signal duel_declined(by_id: int, by_name: String, reason: String)
signal duel_cancelled(from_id: int)
signal duel_finished(duel: Dictionary)
## Someone in the room, or this character, put on another outfit.
signal outfit_changed(player_id: int, outfit: String)

const SEND_RATE := 10.0
## Chat lines kept in memory.
const CHAT_LOG_LIMIT := 100
const RECONNECT_SECONDS := 3.0
const OFFLINE_TEXT := "Sem conexão com o servidor. Espere reconectar."
const STAGE_REPLY_SECONDS := 6.0
## Closing codes after which reconnecting would not help.
const FINAL_CLOSE_CODES := [4001, 4003, 4009]
## Seconds a ranked duel invite stays open (the server's own number).
const DUEL_INVITE_SECONDS := 20.0

const ERROR_TEXT := {
	"LEVEL_TOO_LOW": "Seu nível ainda não basta para essa fase.",
	"STAGE_LOCKED": "Essa fase ainda não abriu.",
	"CHAT_TOO_FAST": "Calma, espere um pouco para mandar mais mensagens.",
	"NO_GUILD": "Você ainda não está numa guilda.",
	"REPLACED": "Seu personagem entrou no jogo em outro aparelho.",
	"UNAUTHORIZED": "Entre de novo com sua conta para jogar online.",
	"FORBIDDEN": "Esse personagem não é da sua conta.",
	"SERVER_FULL": "O mundo está cheio agora. Tente de novo daqui a pouco.",
	"IN_STAGE": "Você já está numa fase.",
	"NOT_IN_STAGE": "Você não está numa fase.",
	"NOT_ENOUGH_GEMS": "Você não tem gemas suficientes para reviver.",
	"REVIVE_USED": "Você já reviveu nesta fase.",
	"DUEL_EXPIRED": "Esse convite de duelo não está mais aberto.",
	"DUEL_NOT_FREE": "Você só pode duelar na cidade, fora do portal.",
	"DUEL_SELF": "Você não pode duelar consigo mesmo.",
	"DUELS_CLOSED": "Os duelos estão fechados agora.",
}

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
## The character's guild, as the server says; empty while it has none.
var guild_name := ""

var _ws: WebSocketPeer = null
var _welcomed := false
var _hello_sent := false
var _want_online := false
var _reconnect_in := -1.0
var _status := "Desconectado"
var _last_sent := {}
var _stage_reply: Dictionary = {}
var _revive_reply: Dictionary = {}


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
	_set_status("Desconectado")


func _open() -> String:
	_close()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 256 * 1024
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
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _hello_sent:
				_hello_sent = true
				_send({"t": "hello", "token": ApiClient.token, "playerId": int(ApiClient.active_player.get("id", 0))})
			while _ws != null and _ws.get_available_packet_count() > 0:
				var parsed: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if parsed is Dictionary:
					_handle(parsed)
		WebSocketPeer.STATE_CLOSED:
			var code := _ws.get_close_code()
			_ws = null
			_close()
			if not raid_view.is_empty():
				_set_raid({})
			if code in FINAL_CLOSE_CODES:
				_want_online = false
				_set_status("Desconectado")
			elif _want_online:
				_reconnect_in = RECONNECT_SECONDS
				_set_status("Reconectando...")
			else:
				_set_status("Desconectado")


func _handle(m: Dictionary) -> void:
	match str(m.get("t", "")):
		"welcome":
			_welcomed = true
			remote_players.clear()
			for p in m.get("players", []):
				_put(p)
			players_changed.emit()
			var you: Dictionary = m.get("you", {})
			position_corrected.emit(Vector2(float(you.get("x", 0)), float(you.get("y", 0))))
			_set_status("Conectado ao mundo")
		"joined":
			_put(m.get("player", {}))
			players_changed.emit()
			_set_status("Conectado ao mundo")
		"outfit":
			var who := int(m.get("id", 0))
			var outfit := str(m.get("outfit", "")).substr(0, 32)
			if remote_players.has(who):
				remote_players[who]["outfit"] = outfit
			outfit_changed.emit(who, outfit)
		"left":
			if remote_players.erase(int(m.get("id", 0))):
				players_changed.emit()
				_set_status("Conectado ao mundo")
		"state":
			_replace_players(m.get("players", []))
		"chat":
			var channel := "guild" if str(m.get("channel", "global")) == "guild" else "global"
			var entry := {"channel": channel, "name": str(m.get("name", "")).substr(0, 24), "text": str(m.get("text", "")).substr(0, 120)}
			_log_chat(entry)
			var chat := get_node_or_null("/root/ChatManager")
			if chat != null and chat.has_method("add_message"):
				chat.add_message(channel, entry["name"], entry["text"])
			chat_received.emit(channel, entry["name"], entry["text"])
		"guild":
			var g = m.get("guild")
			guild_name = str(g.get("name", "")).substr(0, 20) if g is Dictionary else ""
			guild_changed.emit(guild_name)
		"correction":
			position_corrected.emit(Vector2(float(m.get("x", 0)), float(m.get("y", 0))))
		"stage_entered":
			in_stage = str(m.get("stageId", ""))
			stage_loot = m["loot"] if m.get("loot") is Dictionary else {}
			_set_raid({})
			remote_players.clear()
			players_changed.emit()
			_stage_reply = {"ok": true}
		"stage_left":
			in_stage = ""
			stage_loot = {}
			_last_sent = {}
			position_corrected.emit(Vector2(float(m.get("x", 0)), float(m.get("y", 0))))
		"stage_recorded":
			_on_stage_recorded(m)
		"portal_countdown":
			portal_countdown.emit(int(m.get("id", 0)), str(m.get("name", "")).substr(0, 24),
				str(m.get("stageId", "")).substr(0, 64), clampf(float(m.get("seconds", 3)), 0.0, 10.0))
		"portal_cancel":
			portal_cancelled.emit(int(m.get("id", 0)))
		"raid_state":
			_set_raid(_clean_raid(m))
		"raid_start":
			raid_started.emit(clampi(int(m.get("count", 0)), 0, 99))
		"raid_end":
			raid_ended.emit(bool(m.get("won", false)))
		"system":
			var notice := {"channel": "global", "name": "Aviso", "text": str(m.get("text", "")).substr(0, 160)}
			_log_chat(notice)
			chat_received.emit("global", notice["name"], notice["text"])
		"duel_invited":
			duel_invited.emit(int(m.get("from", 0)), str(m.get("name", "")).substr(0, 24), int(m.get("level", 1)), DUEL_INVITE_SECONDS)
		"duel_sent":
			duel_sent.emit(int(m.get("to", 0)), str(m.get("name", "")).substr(0, 24))
		"duel_declined":
			duel_declined.emit(int(m.get("by", 0)), str(m.get("name", "")).substr(0, 24), str(m.get("reason", "")).substr(0, 40))
		"duel_cancel":
			duel_cancelled.emit(int(m.get("from", 0)))
		"duel_result":
			_on_duel_result(m.get("duel"))
		"raid_reward":
			if m.get("goldBalance") != null:
				ApiClient._set_gold(int(m.get("goldBalance", 0)))
			if m.get("gemsBalance") != null:
				gems_updated.emit(int(m.get("gemsBalance", 0)))
			raid_rewarded.emit(maxi(0, int(m.get("gold", 0))), maxi(0, int(m.get("gems", 0))))
		"revived":
			gems_updated.emit(int(m.get("gems", 0)))
			_revive_reply = {"ok": true, "gems": int(m.get("gems", 0))}
		"error":
			_on_error(m)


func _replace_players(players: Array) -> void:
	# The server always sends the whole room, so this list replaces ours.
	var seen := {}
	var changed := false
	for p in players:
		var id := int(p.get("id", 0))
		seen[id] = true
		changed = _put(p) or changed
	for id in remote_players.keys():
		if not seen.has(id):
			remote_players.erase(id)
			changed = true
	if changed:
		players_changed.emit()


func _log_chat(entry: Dictionary) -> void:
	chat_log.append(entry)
	if chat_log.size() > CHAT_LOG_LIMIT:
		chat_log.pop_front()


## The server's word on a finished stage: gems, gold, level and items.
func _on_stage_recorded(m: Dictionary) -> void:
	if m.has("gems"):
		gems_updated.emit(int(m.get("gems", 0)))
	if m.get("gold") != null:
		ApiClient._set_gold(int(m.get("gold", 0)))
	if m.has("level"):
		ApiClient.apply_server_level(int(m.get("level", 1)), int(m.get("experience", 0)))
	ApiClient.apply_items(m.get("items"))
	stage_recorded.emit(m)


func _on_duel_result(duel: Variant) -> void:
	if duel is Dictionary:
		var own := int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
		if duel.get("goldBalance") != null and own > 0 and int(duel.get("winnerId", 0)) == own:
			ApiClient._set_gold(int(duel.get("goldBalance", 0)))
		duel_finished.emit(duel)


func _on_error(m: Dictionary) -> void:
	var code := str(m.get("code", ""))
	var text := str(ERROR_TEXT.get(code, "O servidor recusou: %s" % str(m.get("message", code))))
	if code in ["LEVEL_TOO_LOW", "STAGE_LOCKED", "IN_STAGE", "NOT_IN_STAGE"] and _stage_reply.is_empty():
		_stage_reply = {"ok": false, "message": text}
	if code in ["NOT_ENOUGH_GEMS", "REVIVE_USED", "NOT_IN_STAGE"] and _revive_reply.is_empty():
		_revive_reply = {"ok": false, "message": text, "code": code}
	server_error.emit(text)


func _put(p: Dictionary) -> bool:
	var id := int(p.get("id", 0))
	if id <= 0:
		return false
	var is_new := not remote_players.has(id)
	remote_players[id] = {
		"name": str(p.get("name", "")).substr(0, 24),
		"vocation": str(p.get("vocation", "knight")).to_lower().substr(0, 16),
		"outfit": str(p.get("outfit", "")).substr(0, 32),
		"level": int(p.get("level", 1)),
		"pos": Vector2(float(p.get("x", 0)), float(p.get("y", 0))),
		"anim": str(p.get("anim", "idle")) + str(p.get("dir", "down")),
		"time": Time.get_ticks_msec(),
	}
	return is_new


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
	_send({"t": "chat", "text": clean, "channel": "guild" if channel == "guild" else "global"})


## Messages of one channel, oldest first.
func chat_lines(channel: String) -> Array:
	return chat_log.filter(func(e: Dictionary) -> bool: return str(e.get("channel", "global")) == channel)


## Tells the others in town that this player is about to go through the portal.
func send_portal_countdown(stage_id: String) -> void:
	if is_online() and in_stage.is_empty():
		_send({"t": "portal_countdown", "stageId": stage_id.substr(0, 64)})


## A hit on a world-invasion monster. The server decides if it lands and how hard.
## Asks another character in town for a ranked duel.
func send_duel_invite(player_id: int) -> void:
	if is_online() and in_stage.is_empty() and player_id > 0:
		_send({"t": "duel_invite", "to": player_id})


## Answers a ranked duel invite.
func send_duel_answer(from_id: int, accept: bool) -> void:
	if is_online() and from_id > 0:
		_send({"t": "duel_answer", "from": from_id, "accept": accept})


func send_raid_hit(invader_id: int) -> void:
	if is_online() and in_stage.is_empty() and invader_id > 0:
		_send({"t": "raid_hit", "id": invader_id})


func _set_raid(view: Dictionary) -> void:
	raid_view = view if bool(view.get("active", false)) else {}
	raid_changed.emit(raid_view)


## Keeps only the fields the game uses, with sane limits.
func _clean_raid(m: Dictionary) -> Dictionary:
	var invaders: Array = []
	var raw = m.get("invaders", [])
	if raw is Array:
		for inv in (raw as Array).slice(0, 40):
			if inv is Dictionary:
				invaders.append({
					"id": int(inv.get("id", 0)),
					"pos": Vector2(float(inv.get("x", 0)), float(inv.get("y", 0))),
					"hp": maxf(0.0, float(inv.get("hp", 0))),
					"max": maxf(1.0, float(inv.get("max", 1))),
					"boss": str(inv.get("boss", "")).substr(0, 64),
				})
	var ends = m.get("endsAt")
	return {"active": bool(m.get("active", false)), "endsAt": float(ends) if ends != null else 0.0, "invaders": invaders}


func send_portal_cancel() -> void:
	if is_online() and in_stage.is_empty():
		_send({"t": "portal_cancel"})


## Asks the server to enter a stage. Returns {ok} or {ok: false, message}.
func enter_stage(stage_id: String, danger: int = 0) -> Dictionary:
	if not is_online():
		return {"ok": false, "message": OFFLINE_TEXT}
	_stage_reply = {}
	_send({"t": "enter_stage", "stageId": stage_id, "danger": danger})
	var waited := 0.0
	while _stage_reply.is_empty() and waited < STAGE_REPLY_SECONDS and is_online():
		await get_tree().process_frame
		waited += get_process_delta_time()
	if _stage_reply.is_empty():
		return {"ok": false, "message": "O servidor não respondeu. Tente de novo."}
	return _stage_reply


func leave_stage() -> void:
	if is_online() and not in_stage.is_empty():
		_send({"t": "leave_stage"})
	in_stage = ""


## Pays the revive cost in gems for the stage this session is in.
## The server checks the balance and allows one revive per entry.
func revive() -> Dictionary:
	if not is_online() or in_stage.is_empty():
		return {"ok": false, "message": "Você não está numa fase online."}
	_revive_reply = {}
	_send({"t": "revive"})
	var waited := 0.0
	while _revive_reply.is_empty() and waited < STAGE_REPLY_SECONDS and is_online():
		await get_tree().process_frame
		waited += get_process_delta_time()
	if _revive_reply.is_empty():
		return {"ok": false, "message": "O servidor não respondeu. Tente de novo."}
	return _revive_reply


## Sends the end of a stage run; the server measures the time itself.
## Returns false when there is no online run to report.
func report_stage_result(cleared: bool, kills: int = 0) -> bool:
	if not is_online() or in_stage.is_empty():
		return false
	_send({"t": "stage_result", "cleared": cleared, "kills": maxi(kills, 0)})
	return true
