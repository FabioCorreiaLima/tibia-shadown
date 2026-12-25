extends SceneTree
## The game keeps global and guild chat apart and learns its guild from the server.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _run() -> void:
	await process_frame
	var net: Node = root.get_node("NetworkManager")
	var heard: Array = []
	net.chat.received.connect(func(c: String, n: String, t: String) -> void: heard.append([c, n, t]))
	net._handle({"t": "guild", "guild": {"name": "Lobos"}})
	_check(net.chat.guild_name == "Lobos", "guild name from the server")
	net._handle({"t": "chat", "channel": "guild", "name": "Bia", "text": "oi guilda"})
	net._handle({"t": "chat", "name": "Aldo", "text": "oi cidade"})
	_check(heard == [["guild", "Bia", "oi guilda"], ["global", "Aldo", "oi cidade"]], "signal carries the channel")
	_check(net.chat.lines("guild").size() == 1 and net.chat.lines("global").size() == 1, "lines split by channel")
	net._handle({"t": "chat", "channel": "outro", "name": "X", "text": "y"})
	_check(net.chat.lines("global").size() == 2, "unknown channel counts as global")
	net._handle({"t": "guild", "guild": null})
	_check(net.chat.guild_name == "", "no guild clears the name")
	if _failures.is_empty():
		print("CHAT_CHANNELS_TEST_PASSED")
	else:
		print("CHAT_CHANNELS_TEST_FAILED %d" % _failures.size())
	quit(0 if _failures.is_empty() else 1)
