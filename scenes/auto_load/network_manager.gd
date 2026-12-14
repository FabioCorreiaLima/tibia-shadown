extends Node
## Shared town over the network, using Godot's high-level multiplayer (ENet).
##
## Today one player hosts a room (host) and others join by IP address (join).
## Each player sends their position, name and vocation a few times a second,
## and every game shows the others walking around the town.  There is no
## dedicated server yet: the host's game is the server, so it works on a local
## network or with a direct IP/port that the host opened.

signal status_changed(text: String)
signal players_changed

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 16
const SEND_RATE := 10.0

## peer id -> {name, vocation, pos (Vector2), anim, time}
var remote_players: Dictionary = {}
var local_name := "Aventureiro"
var local_vocation := "knight"

var _peer: ENetMultiplayerPeer = null
var _status := "Sozinho"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void: _set_status("Conectado à sala"))
	multiplayer.connection_failed.connect(func() -> void:
		_close()
		_set_status("Não foi possível conectar")
	)
	multiplayer.server_disconnected.connect(func() -> void:
		_close()
		_set_status("A sala foi fechada")
	)


func is_online() -> bool:
	return _peer != null and _peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func status_text() -> String:
	return _status


func player_count() -> int:
	return remote_players.size() + 1


## Opens a room on this device. Returns an empty string or the error.
func host(port: int = DEFAULT_PORT) -> String:
	_close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		_set_status("Não foi possível abrir a sala")
		return "Não foi possível abrir a sala na porta %d (erro %d)." % [port, err]
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_set_status("Sala aberta na porta %d" % port)
	return ""


## Joins a room by address. The result comes later through status_changed.
func join(address: String, port: int = DEFAULT_PORT) -> String:
	_close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		_set_status("Endereço inválido")
		return "Não foi possível conectar em %s:%d (erro %d)." % [address, port, err]
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_set_status("Conectando em %s:%d" % [address, port])
	return ""


func leave() -> void:
	_close()
	_set_status("Sozinho")


func _close() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if not remote_players.is_empty():
		remote_players.clear()
		players_changed.emit()


func _set_status(text: String) -> void:
	_status = text
	status_changed.emit(text)


## Called by the town a few times a second with the local player's state.
func send_state(pos: Vector2, anim: String = "") -> void:
	if not is_online() or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_receive_state.rpc(pos, local_name, local_vocation, anim)


@rpc("any_peer", "unreliable_ordered", "call_remote")
func _receive_state(pos: Vector2, player_name: String, vocation: String, anim: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var is_new := not remote_players.has(sender)
	remote_players[sender] = {
		"name": player_name.substr(0, 24),
		"vocation": vocation.substr(0, 16),
		"pos": pos,
		"anim": anim.substr(0, 24),
		"time": Time.get_ticks_msec(),
	}
	if is_new:
		players_changed.emit()


func _on_peer_connected(_id: int) -> void:
	if is_host():
		_set_status("Sala aberta: %d jogadores" % (multiplayer.get_peers().size() + 1))


func _on_peer_disconnected(id: int) -> void:
	if remote_players.erase(id):
		players_changed.emit()
	if is_host():
		_set_status("Sala aberta: %d jogadores" % (multiplayer.get_peers().size() + 1))
