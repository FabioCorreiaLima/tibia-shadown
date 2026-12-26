extends SceneTree
## Friends: the list, the count in the menu, the conversation and the news of the game.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/friends_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _friend(id: int, player_name: String, status: String, unread: int = 0, online: bool = false) -> Dictionary:
	return {"playerId": id, "name": player_name, "level": 12, "vocation": "knight", "status": status, "unread": unread, "online": online}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var hud: Node = current_scene.hud
	api.town.apply({"friends": {"waiting": 3}})
	_check(hud.menu_button.text == "Menu (3)", "the menu says how many wait: %s" % hud.menu_button.text)
	var friends: RefCounted = api.friends
	friends.apply({"mostFriends": 50, "friends": [_friend(1, "Bia", "sent"), _friend(2, "Davi", "friend"), _friend(3, "Caio", "friend", 0, true),
		_friend(4, "Zeca", "friend", 2), _friend(5, "Lia", "received")]})
	_check(friends.waiting == 3 and hud.menu_button.text == "Menu (3)", "two messages and a request")
	var window: RefCounted = current_scene.windows.friends
	window.open_friends()
	_check(window.is_open(), "the window is open")
	await _frames(4)
	window._refresh()
	var order: Array = window._list.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).map(func(n: Node) -> String: return str(n.name))
	_check(order == ["Friend_5", "Friend_4", "Friend_3", "Friend_2", "Friend_1"], "who waits comes first, then who is online: %s" % str(order))
	_check(window._balance.text == "Amigos: 3 de 50", "counts the friends: %s" % window._balance.text)
	_check((window._list.find_child("Talk_4", true, false) as Button).text == "Ler 2 recados", "says what is unread")
	_check(window._list.find_child("Accept_5", true, false) != null and window._list.find_child("Cancel_1", true, false) != null, "requests can be answered and taken back")
	await _check_chat(window)
	_check_updates()
	friends.forget()
	_check(hud.menu_button.text == "Menu", "nothing waits for nobody")
	if _failures == 0:
		print("FRIENDS_TEST_PASSED")
	quit(mini(_failures, 1))


func _check_chat(friends: RefCounted) -> void:
	(friends._list.find_child("Talk_4", true, false) as Button).pressed.emit()
	await _frames(4)
	var chat: RefCounted = current_scene.windows.friend_chat
	_check(chat._error.visible, "without the server it says why")
	chat.show_messages({"maxLength": 200, "messages": [{"id": 1, "from": 4, "text": "Oi", "at": ""}, {"id": 2, "from": 9, "text": "Olá", "at": ""}]})
	await _frames(1)
	var lines: Array = chat._history.find_children("Message_*", "", true, false)
	_check(lines.size() == 2 and _texts(chat._history) == "Oi\nOlá", "both sides show: %s" % _texts(chat._history))
	_check(chat._input.max_length == 200, "the server says how long a message may be")
	chat._input.text = "Vamos?"
	await chat._send()
	_check(chat._input.text == "Vamos?" and not chat._send_button.disabled, "what was not sent stays there")


func _check_updates() -> void:
	var updates: RefCounted = current_scene.windows.updates
	updates.open_updates()
	updates.show_notes([{"date": "2026-12-26T15:00:00.000Z", "title": "Amigos", "lines": ["Recados."]}])
	_check(_texts(updates._list).contains("Amigos\n26/12/2026\n• Recados."), "the news: %s" % _texts(updates._list))
