class_name ChatNet
extends NetPart
## The chat of the room and of the guild, and the server's notices.

## channel is "global" (the room you are in) or "guild" (your guild, anywhere).
signal received(channel: String, player_name: String, text: String)
## The server said which guild this character is in (empty: none).
signal guild_changed(guild_name: String)

## Lines kept in memory.
const HISTORY_LIMIT := 100

## Messages heard in this session, oldest first: {channel, name, text}.
var history: Array = []
## The character's guild, as the server says; empty while it has none.
var guild_name := ""


func handlers() -> Dictionary:
	return {"chat": _on_chat, "system": _on_system, "guild": _on_guild}


func on_left() -> void:
	history.clear()
	guild_name = ""


func send(text: String, channel: String = "global") -> void:
	var clean := text.strip_edges().substr(0, ServerMessages.CHAT_LIMIT)
	if not clean.is_empty() and _net.is_online():
		_net.send({"t": "chat", "text": clean, "channel": ServerMessages.chat_channel(channel)})


## Messages of one channel, oldest first.
func lines(channel: String) -> Array:
	return history.filter(func(line: Dictionary) -> bool: return line["channel"] == channel)


func _on_chat(message: Dictionary) -> void:
	_hear(ServerMessages.chat_line(message))


func _on_system(message: Dictionary) -> void:
	_hear({
		"channel": "global",
		"name": "Aviso",
		"text": ServerMessages.text(message, "text", ServerMessages.NOTICE_LIMIT),
	})


func _on_guild(message: Dictionary) -> void:
	guild_name = ServerMessages.guild_name(message)
	guild_changed.emit(guild_name)


func _hear(line: Dictionary) -> void:
	history.append(line)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()
	received.emit(line["channel"], line["name"], line["text"])
