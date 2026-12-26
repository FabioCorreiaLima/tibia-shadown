class_name FriendChatWindow
extends TownWindow
## The conversation with one friend. The messages stay on the server, so they
## arrive even when the friend is out of the game.

var _friend_id := 0
var _on_read: Callable
var _history: VBoxContainer
var _input: LineEdit
var _send_button: Button
var _error: Label


## `on_read` runs once the messages are read, so the list behind shows it.
func open_with(friend: Dictionary, on_read: Callable) -> void:
	_friend_id = int(friend["playerId"])
	_on_read = on_read
	var shell := _hub.desk.open_modal("Conversa com %s" % friend["name"], "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	_history = _add_list(body, "FriendMessages")
	(_history.get_parent() as TouchScroll).follows_end = true
	_error = PixelUI.make_label("", 14, PixelUI.ERROR_TEXT, true)
	_error.name = "FriendChatError"
	_error.visible = false
	body.add_child(_error)
	body.add_child(_writing_row())
	_show_only(_history, LOADING_TEXT)
	_read()
	_read_on_news(shell["layer"])


func _writing_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_input = LineEdit.new()
	_input.name = "FriendChatInput"
	_input.placeholder_text = "Escreva um recado"
	_input.custom_minimum_size = Vector2(0, 44)
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(func(_text: String) -> void: _send())
	row.add_child(_input)
	_send_button = PixelUI.make_button("Enviar", Vector2(96, 44), true)
	_send_button.name = "FriendChatSend"
	_send_button.size_flags_horizontal = Control.SIZE_FILL
	_send_button.pressed.connect(_send)
	row.add_child(_send_button)
	return row


func _read() -> void:
	var history := _history
	var answer: Dictionary = await ApiClient.friends.messages(_friend_id)
	if history != _history or not is_instance_valid(history):
		return
	_take(answer)
	_on_read.call()


func _send() -> void:
	var text := _input.text.strip_edges()
	if text.is_empty() or _send_button.disabled:
		return
	_send_button.disabled = true
	var history := _history
	var answer: Dictionary = await ApiClient.friends.write(_friend_id, text)
	if history != _history or not is_instance_valid(history):
		return
	_send_button.disabled = false
	_take(answer)
	# What was not sent stays there to try again.
	if answer.ok:
		_input.text = ""


func _take(answer: Dictionary) -> void:
	_error.visible = not answer.ok
	if answer.ok:
		show_messages(answer.data)
	else:
		_error.text = str(answer.error)


## Shows the server's answer; public so tests can feed it.
func show_messages(data: Dictionary) -> void:
	_input.max_length = int(data["maxLength"])
	if data["messages"].is_empty():
		_show_only(_history, "Vocês ainda não conversaram.")
		return
	PixelUI.clear(_history)
	for message: Dictionary in data["messages"]:
		_history.add_child(_line(message))


## The friend's on the left; one's own on the right, in gold.
func _line(message: Dictionary) -> PanelContainer:
	var from_friend := int(message["from"]) == _friend_id
	var bubble := PanelContainer.new()
	bubble.name = "Message_%d" % int(message["id"])
	bubble.add_theme_stylebox_override("panel", FantasySkin.field_style())
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var text := PixelUI.make_label(str(message["text"]), 15, PixelUI.LIGHT_TEXT if from_friend else PixelUI.GOLD, false)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if from_friend else HORIZONTAL_ALIGNMENT_RIGHT
	bubble.add_child(text)
	return bubble


func _read_on_news(window: Node) -> void:
	NetworkManager.friends.news.connect(_read)
	window.tree_exiting.connect(NetworkManager.friends.news.disconnect.bind(_read))
