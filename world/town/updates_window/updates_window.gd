class_name UpdatesWindow
extends TownWindow
## What is new in the game, version by version.

var _list: VBoxContainer


func open_updates() -> void:
	var shell := _hub.desk.open_modal("Novidades", "O que mudou no jogo", Vector2(560, 720))
	_list = _add_list(shell["body"], "UpdatesList")
	_show_only(_list, LOADING_TEXT)
	var list := _list
	var answer: Dictionary = await ApiClient.updates.latest()
	if list != _list or not is_instance_valid(list):
		return
	if ApiPart.answered(answer):
		show_notes(answer.data["items"])
	else:
		_show_only(_list, str(answer.error))


## Shows the server's notes; public so tests can feed it.
func show_notes(notes: Array) -> void:
	if notes.is_empty():
		_show_only(_list, "Nenhuma novidade por enquanto.")
		return
	PixelUI.clear(_list)
	for note: Dictionary in notes:
		_list.add_child(PixelUI.make_label(str(note["title"]), 18, PixelUI.GOLD, false))
		_list.add_child(PixelUI.make_label(LocalDate.text(str(note["date"])), 13, PixelUI.MUTED_TEXT, false))
		for line: String in note["lines"]:
			_list.add_child(PixelUI.make_label("• " + line, 15, PixelUI.LIGHT_TEXT, false))
