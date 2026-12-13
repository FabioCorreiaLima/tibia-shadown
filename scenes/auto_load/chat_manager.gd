extends Node

signal message_received(channel: String, message: Dictionary)
signal channel_switched(channel: String)

const CHANNEL_GLOBAL := "global"
const CHANNEL_GUILD := "guild"

var _messages: Dictionary = {
	"global": [],
	"guild": [],
}

var _max_messages_per_channel := 100
var _current_channel: String = "global"
var _guild_name: String = "Sem Guilda"
var _player_name: String = "Jogador"

func _ready() -> void:
	# Mensagem de boas-vindas no canal global
	add_system_message("global", "Bem-vindo ao Tibia Shadown! Digite no chat para conversar.")

func set_player_name(name: String) -> void:
	_player_name = name

func set_guild_name(name: String) -> void:
	_guild_name = name

func get_current_channel() -> String:
	return _current_channel

func get_guild_name() -> String:
	return _guild_name

func get_player_name() -> String:
	return _player_name

func switch_channel(channel: String) -> void:
	if channel != "global" and channel != "guild":
		return
	_current_channel = channel
	channel_switched.emit(channel)

func get_messages(channel: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for msg in _messages.get(channel, []):
		if msg is Dictionary:
			result.append(msg)
	return result

func add_message(channel: String, author: String, text: String, is_system: bool = false) -> void:
	if not _messages.has(channel):
		_messages[channel] = []

	var message := {
		"author": author,
		"text": text,
		"time": Time.get_datetime_string_from_system(),
		"is_system": is_system,
	}

	_messages[channel].append(message)

	if _messages[channel].size() > _max_messages_per_channel:
		_messages[channel].pop_front()

	message_received.emit(channel, message)

func add_system_message(channel: String, text: String) -> void:
	add_message(channel, "Sistema", text, true)

func send_message(text: String) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return

	add_message(_current_channel, _player_name, text)

	# Echo para o outro canal se for global (simulação simples)
	if _current_channel == "global":
		pass

func send_guild_message(text: String) -> void:
	if _guild_name == "Sem Guilda":
		add_system_message("global", "Você não está em uma guilda.")
		return
	send_message_to_channel("guild", text)

func send_message_to_channel(channel: String, text: String) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	add_message(channel, _player_name, text)
