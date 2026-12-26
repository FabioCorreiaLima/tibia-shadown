class_name FriendsWindow
extends ServiceWindow
## The friends of the character: who is online, the requests to answer and the
## door to each conversation. Only friends can write to each other.

## Who comes first in the list.
const ORDER := {FriendsApi.RECEIVED: 0, FriendsApi.FRIEND: 1, FriendsApi.SENT: 2}


func open_friends() -> void:
	_open_service("Friends", "Amigos", "Recados chegam mesmo com o amigo fora do jogo", "Peça amizade pelo nome do personagem.", "heart")
	var search := PixelUI.make_search("Friend", "Nome do personagem", _ask)
	(search.get_node("FriendFind") as Button).text = "Convidar"
	var body := _result.get_parent()
	body.add_child(search)
	body.move_child(search, _list.get_parent().get_index())
	_load(ApiClient.friends.refresh, false)
	_reload_on_news()


func is_open() -> bool:
	return is_instance_valid(_list)


func _refresh() -> void:
	super._refresh()
	if is_instance_valid(_balance):
		_balance.text = "Amigos: %d de %d" % [_with_status(FriendsApi.FRIEND).size(), ApiClient.friends.most]


func _fill_list() -> void:
	var friends := ApiClient.friends.list.duplicate()
	if friends.is_empty():
		_show_only(_list, "Você ainda não tem amigos aqui. Convide alguém pelo nome.")
		return
	friends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _place(a) < _place(b))
	for friend: Dictionary in friends:
		_list.add_child(_card(friend))


## Requests first, then who wrote, who is online and the rest by name.
static func _place(friend: Dictionary) -> Array:
	return [ORDER.get(friend["status"], 9), 0 if int(friend["unread"]) > 0 else 1, 0 if friend["online"] else 1, str(friend["name"]).to_lower()]


func _card(friend: Dictionary) -> IconCard:
	var id := int(friend["playerId"])
	var card := IconCard.for_player(friend, "", false)
	card.name = "Friend_%d" % id
	match str(friend["status"]):
		FriendsApi.RECEIVED:
			card.set_outline(PixelUI.GOLD)
			card.add_text("Quer ser seu amigo.", PixelUI.GOLD)
			card.add_choices(_button("Aceitar", "Accept", id, ApiClient.friends.accept, "Agora vocês são amigos.", true),
				_button("Recusar", "Refuse", id, ApiClient.friends.remove, "Pedido recusado.", false))
		FriendsApi.SENT:
			card.add_text("Ainda não respondeu.")
			card.add_action(_button("Cancelar", "Cancel", id, ApiClient.friends.remove, "Pedido retirado.", false))
		_:
			card.add_text("Online agora" if friend["online"] else "Fora do jogo", IconCard.GOOD if friend["online"] else PixelUI.MUTED_TEXT)
			var unread := int(friend["unread"])
			var talk := PixelUI.make_button("Conversar" if unread == 0 else "Ler %s" % PixelUI.count_text(unread, "recado", "recados"), Vector2.ZERO, true)
			talk.name = "Talk_%d" % id
			talk.pressed.connect(_hub.windows.friend_chat.open_with.bind(friend, _reload))
			var end := PixelUI.make_button("Desfazer")
			end.name = "Remove_%d" % id
			end.pressed.connect(_ask_remove.bind(friend, end))
			card.add_choices(talk, end)
	return card


func _button(text: String, prefix: String, id: int, action: Callable, done_text: String, primary: bool) -> Button:
	var button := PixelUI.make_button(text, Vector2.ZERO, primary)
	button.name = "%s_%d" % [prefix, id]
	button.pressed.connect(func() -> void:
		_request(button, action.bind(id), func(_data: Dictionary) -> String: return done_text))
	return button


func _ask(player_name: String) -> void:
	var clean := player_name.strip_edges()
	if clean.is_empty():
		return
	var find := _result.get_parent().find_child("FriendFind", true, false) as Button
	await _request(find, ApiClient.friends.ask.bind(clean), func(_data: Dictionary) -> String: return "Pronto: %s já está na sua lista." % clean)
	if is_instance_valid(find):
		find.disabled = false


func _ask_remove(friend: Dictionary, button: Button) -> void:
	ConfirmDialog.ask(_hub, "Desfazer amizade", "%s sai da sua lista e você sai da lista de %s." % [friend["name"], friend["name"]], "Desfazer",
		_request.bind(button, ApiClient.friends.remove.bind(int(friend["playerId"])), func(_data: Dictionary) -> String: return "Amizade desfeita."))


func _with_status(status: String) -> Array:
	return ApiClient.friends.list.filter(func(friend: Dictionary) -> bool: return friend["status"] == status)


func _reload() -> void:
	_load(ApiClient.friends.refresh, true)


## Reads the list again when the server says something changed, while it is open.
func _reload_on_news() -> void:
	NetworkManager.friends.news.connect(_reload)
	_list.tree_exiting.connect(NetworkManager.friends.news.disconnect.bind(_reload))
