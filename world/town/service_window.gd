class_name ServiceWindow
extends TownWindow
## A townsperson's paid service (forge, enchantments, outfits, bank): what the
## character has to spend, a list of offers and the result of the last one.
## The window extending this fills the list in _fill_list().

var _balance: Label
var _list: VBoxContainer
var _result: Label
var _icon := "gold"
## True while the server answers, so two taps don't pay twice.
var _busy := false


## Opens the window; nodes are named "<prefix>Gold/Gems", "<prefix>List" and
## "<prefix>Result".
func _open_service(prefix: String, title: String, subtitle: String, note: String, icon: String = "gold") -> void:
	_icon = icon
	var modal: Dictionary = _hub.desk.open_modal(title, subtitle, Vector2(560, 680))
	var body: VBoxContainer = modal["body"]
	_balance = _add_balance(body, icon, prefix + ("Gems" if icon == "gem" else "Gold"))
	body.add_child(PixelUI.make_label(note, 13, PixelUI.MUTED_TEXT, true))
	_list = _add_list(body, prefix + "List")
	_result = PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	_result.name = prefix + "Result"
	_result.visible = false
	body.add_child(_result)
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(_list):
		return
	_balance.text = _gems_text() if _icon == "gem" else _gold_text()
	PixelUI.clear(_list)
	_fill_list()


## Adds the offers to _list.
func _fill_list() -> void:
	pass


## Reads again from the server what the window shows. `known` tells if there is
## something to show meanwhile.
func _load(request: Callable, known: bool) -> void:
	var list := _list
	if not known:
		_show_only(list, LOADING_TEXT)
	var answer: Dictionary = await request.call()
	if list != _list or not is_instance_valid(list) or _busy:
		return
	if answer.ok:
		_refresh()
	elif not known:
		_show_only(list, "%s Feche e abra de novo." % str(answer.error))


## Asks the server for a service. `on_success` turns its answer into the
## sentence the player reads.
func _request(button: Button, request: Callable, on_success: Callable) -> void:
	if _busy:
		return
	_busy = true
	button.disabled = true
	var answer: Dictionary = await request.call()
	_busy = false
	if not is_instance_valid(_result):
		return
	_say(str(on_success.call(answer.data)) if answer.ok else str(answer.error))
	_refresh()


## Shows the result line at the foot of the window.
func _say(text: String) -> void:
	_result.text = text
	_result.visible = true
