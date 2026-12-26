extends Node
## The online world, through the game server (tibia-back-end, path /ws).
##
## Every player connects to the same server on the internet with the token
## from the login screen. The server owns the town: it says where everyone is,
## checks each step against the walking speed, relays chat and measures how
## long a stage run took. The game is only played online: without a connection
## the town waits for it to come back and no stage opens.
##
## This holds the connection; each subject has its own part in
## autoload/network/, with its messages: NetworkManager.chat.send("oi").

signal status_changed(text: String)
signal server_error(message: String)

const RECONNECT_SECONDS := 3.0
const ONLINE_TEXT := "Conectado ao mundo"
const OFFLINE_TEXT := "Sem conexão com o servidor. Espere reconectar."
const REPLY_SECONDS := 8.0
## Closing codes after which reconnecting would not help.
const FINAL_CLOSE_CODES := [4003, 4009]
## Closing code for a token the server no longer takes.
const UNAUTHORIZED_CLOSE_CODE := 4001
## Errors that say nothing about the question waiting for an answer.
const UNRELATED_ERRORS := ["CHAT_TOO_FAST", "NO_GUILD", "BAD_MESSAGE", "DUEL_EXPIRED", "DUEL_NOT_FREE", "DUEL_SELF",
	"DUEL_LEVEL_RANGE", "DUEL_DAILY_LIMIT", "DUEL_OPPONENT_LIMIT", "DUEL_PAIR_LIMIT", "DUELS_CLOSED"]

var room := RoomNet.new(self)
var chat := ChatNet.new(self)
var stage := StageNet.new(self)
var raid := RaidNet.new(self)
var duels := DuelNet.new(self)
var arena := ArenaNet.new(self)
var friends := FriendNet.new(self)
var _parts: Array[NetPart] = [stage, arena, raid, room, chat, duels, friends]

var _link := ServerLink.new()
var _want_online := false
var _status := "Desconectado"
## What ask() waits for ("stage", "revive" or "raid_arena"), and the answer once it comes.
var _asking := ""
var _answer: Dictionary = {}
## Message type ("t") -> who takes care of it, from every part.
var _handlers: Dictionary = {"error": _on_error}


func _ready() -> void:
	# Keep talking to the server while a menu pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for part in _parts:
		_handlers.merge(part.handlers())
	_link.opened.connect(_say_hello)
	_link.received.connect(_handle)
	_link.closed.connect(_on_connection_closed)
	_link.retry_due.connect(_open)


func _process(delta: float) -> void:
	_link.poll(delta)


# --- Connection ---------------------------------------------------------------

func is_online() -> bool:
	return _link.is_live()


func is_connecting() -> bool:
	return _link.is_connecting()


## Connected and not in a stage.
func is_in_town() -> bool:
	return is_online() and stage.current.is_empty()


func status_text() -> String:
	return _status


func set_status(text: String) -> void:
	_status = text
	status_changed.emit(text)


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
	if not ApiClient.has_active_player():
		return "Entre com sua conta e escolha um personagem para jogar online."
	_want_online = true
	return _open()


func leave() -> void:
	_want_online = false
	_close()
	for part in _parts:
		part.on_left()
	set_status("Desconectado")


func _open() -> String:
	_close()
	var err := _link.open(server_url())
	if err != OK:
		_link.retry_in(RECONNECT_SECONDS)
		set_status("Reconectando...")
		return "Não foi possível falar com o servidor (erro %d)." % err
	set_status("Conectando ao mundo")
	return ""


## Leaves the room and everything that only exists with a connection.
func _close() -> void:
	_link.close()
	for part in _parts:
		part.on_closed()


## The first message of a connection says who we are.
func _say_hello() -> void:
	_link.send({"t": "hello", "token": ApiClient.token, "playerId": int(ApiClient.active_player.get("id", 0))})


func _on_connection_closed(code: int) -> void:
	_close()
	if code == UNAUTHORIZED_CLOSE_CODE:
		_want_online = false
		set_status("Desconectado")
		ApiClient.expire_session()
		return
	if code in FINAL_CLOSE_CODES:
		_want_online = false
	if _want_online:
		_link.retry_in(RECONNECT_SECONDS)
		set_status("Reconectando...")
	else:
		set_status("Desconectado")


# --- Messages -----------------------------------------------------------------

func send(message: Dictionary) -> void:
	_link.send(message)


## Sends a message and waits for its answer: {ok} or {ok: false, message}.
## One question at a time.
func ask(kind: String, message: Dictionary) -> Dictionary:
	if not is_online():
		return {"ok": false, "message": OFFLINE_TEXT}
	if not _asking.is_empty():
		return {"ok": false, "message": "Espere um instante."}
	_asking = kind
	_answer = {}
	_link.send(message)
	var waited := 0.0
	while _answer.is_empty() and waited < REPLY_SECONDS and is_online():
		await get_tree().process_frame
		waited += get_process_delta_time()
	_asking = ""
	return _answer if not _answer.is_empty() else {"ok": false, "message": "O servidor não respondeu. Tente de novo."}


func is_asking(kind: String) -> bool:
	return _asking == kind


func reply(kind: String, answer: Dictionary) -> void:
	if kind == _asking and _answer.is_empty():
		_answer = answer


func _handle(message: Dictionary) -> void:
	var type := str(message.get("t", ""))
	if type == "welcome":
		_link.welcomed = true
	var handler: Callable = _handlers.get(type, Callable())
	if handler.is_valid():
		handler.call(message)


func _on_error(message: Dictionary) -> void:
	var code := str(message.get("code", ""))
	var text := ErrorText.of(code)
	if not _asking.is_empty() and _answer.is_empty() and not code in UNRELATED_ERRORS:
		reply(_asking, {"ok": false, "message": text, "code": code})
		return
	server_error.emit(text)
