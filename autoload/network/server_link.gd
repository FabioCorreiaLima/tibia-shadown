class_name ServerLink
extends RefCounted
## The wire to the game server: opens the WebSocket, turns messages into JSON
## and back, notices silence and counts down to the next try. What the messages
## mean is NetworkManager's business.

## The socket is open: time to say who we are.
signal opened
signal received(message: Dictionary)
## The server closed it (its code) or never welcomed us (-1).
signal closed(code: int)
signal retry_due

## A connection that has not welcomed us by then is dropped.
const CONNECT_SECONDS := 25.0
const HEARTBEAT_SECONDS := 20.0
const INBOUND_BYTES := 256 * 1024

## The server let us in.
var welcomed := false
var _socket: WebSocketPeer = null
var _greeted := false
var _connecting_for := 0.0
var _retry_in := -1.0


func is_live() -> bool:
	return _socket != null and welcomed


func is_connecting() -> bool:
	return _socket != null and not welcomed


func open(url: String) -> Error:
	close()
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = INBOUND_BYTES
	_socket.heartbeat_interval = HEARTBEAT_SECONDS
	_connecting_for = 0.0
	var error := _socket.connect_to_url(url)
	if error != OK:
		_socket = null
	return error


## Also gives up a try that was due.
func close() -> void:
	if _socket != null and _socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_socket.close(1000, "bye")
	_socket = null
	welcomed = false
	_greeted = false
	_retry_in = -1.0


func retry_in(seconds: float) -> void:
	_retry_in = seconds


func send(message: Dictionary) -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(message))


## Called every frame.
func poll(delta: float) -> void:
	if _socket == null:
		_count_down(delta)
		return
	if not welcomed:
		_connecting_for += delta
		if _connecting_for > CONNECT_SECONDS:
			closed.emit(-1)
			return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _greeted:
				_greeted = true
				opened.emit()
			_read_packets()
		WebSocketPeer.STATE_CLOSED:
			closed.emit(_socket.get_close_code())


func _count_down(delta: float) -> void:
	if _retry_in < 0.0:
		return
	_retry_in -= delta
	if _retry_in < 0.0:
		retry_due.emit()


func _read_packets() -> void:
	# A message can close the connection, so the socket is checked every time.
	while _socket != null and _socket.get_available_packet_count() > 0:
		var parsed: Variant = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if parsed is Dictionary:
			received.emit(parsed)
