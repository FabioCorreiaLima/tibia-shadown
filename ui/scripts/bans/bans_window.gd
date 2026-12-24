class_name BansWindow
extends CanvasLayer
## The GM's bans: shuts out the account of a character, with the network it
## plays from or without it, and lets back who is banned.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## The same limits as the server (BAN_RULES and the body of POST /gm/bans).
const SHORTEST_REASON := 3
const LONGEST_REASON := 200
const FOREVER_DAYS := 3650
const NETWORK_DAYS := 30
const DAYS := [["1", "1 dia"], ["7", "7 dias"], ["30", "30 dias"], ["3650", "Para sempre"]]

var _days := 7
var _character: LineEdit
var _reason: LineEdit
var _network: CheckBox
var _ban_button: Button
var _list: VBoxContainer


## Opens above `screen`, the window whose button was tapped.
static func open(screen: CanvasLayer) -> BansWindow:
	var window := BansWindow.new()
	window.layer = screen.layer + 1
	screen.add_child(window)
	return window


func _ready() -> void:
	name = "BansWindow"
	var body: VBoxContainer = ModalShell.build(
		self, "Banimentos", queue_free, Vector2(560, 760), "Só contas de GM veem esta janela.")["body"]
	_character = _add_field(body, "BanCharacter", "Nome do personagem", 60)
	_reason = _add_field(body, "BanReason", "Motivo", LONGEST_REASON)
	body.add_child(PixelUI.make_tabs(DAYS, str(_days), "Days", func(picked: String) -> void: _days = int(picked)))
	_network = CheckBox.new()
	_network.name = "BanNetwork"
	_network.text = "Banir também o IP"
	_network.add_theme_font_size_override("font_size", 16)
	body.add_child(_network)
	body.add_child(PixelUI.make_label(
		"O IP fecha por até %d dias. No celular, a operadora divide o mesmo IP entre muita gente: use só quando banir a conta não bastar." % NETWORK_DAYS,
		13, PixelUI.MUTED_TEXT, true))
	_ban_button = PixelUI.make_button("Banir", Vector2(0, 48), true)
	_ban_button.name = "BanButton"
	_ban_button.pressed.connect(_confirm)
	body.add_child(_ban_button)
	_add_list(body)
	_refresh_button()
	_load()


func _add_field(body: VBoxContainer, field_name: String, hint: String, longest: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = field_name
	field.placeholder_text = hint
	field.max_length = longest
	PixelUI.style_line_edit(field)
	field.text_changed.connect(func(_text: String) -> void: _refresh_button())
	body.add_child(field)
	return field


func _add_list(body: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "BanList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func _refresh_button() -> void:
	_ban_button.disabled = _character.text.strip_edges().is_empty() or _reason.text.strip_edges().length() < SHORTEST_REASON


func _confirm() -> void:
	var what := "a conta e o IP" if _network.button_pressed else "a conta"
	var time := "para sempre" if _days == FOREVER_DAYS else "por %s" % PixelUI.count_text(_days, "dia", "dias")
	ConfirmDialog.ask(self, "Banir jogador", "Banir %s de %s %s?" % [what, _character.text.strip_edges(), time], "Banir", _ban)


func _ban() -> void:
	_ban_button.disabled = true
	var character := _character.text.strip_edges()
	var result: Dictionary = await ApiClient.ban(character, _days, _reason.text.strip_edges(), _network.button_pressed)
	if not is_inside_tree():
		return
	if result.get("ok", false):
		Toasts.say(self, "%s foi banido do jogo." % character, PixelUI.GOLD)
		_character.clear()
		_reason.clear()
		_network.button_pressed = false
		_load()
	else:
		_say_error(result)
	_refresh_button()


func _lift(user_id: int) -> void:
	var result: Dictionary = await ApiClient.lift_ban(user_id)
	if not is_inside_tree():
		return
	if not result.get("ok", false):
		_say_error(result)
	_load()


func _load() -> void:
	var result: Dictionary = await ApiClient.bans()
	if not is_inside_tree():
		return
	if result.get("ok", false) and result.get("data") is Dictionary:
		show_bans(result.data.get("items", []))
	else:
		_say_error(result)


func show_bans(bans: Array) -> void:
	PixelUI.clear(_list)
	if bans.is_empty():
		_list.add_child(PixelUI.make_label("Ninguém está banido.", 15, PixelUI.MUTED_TEXT, false))
	for ban: Dictionary in bans:
		_list.add_child(_row(ban))


func _row(ban: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	var lines := PackedStringArray([", ".join(PackedStringArray(ban.get("characters", []))), "Até %s" % day_of(str(ban.get("until", "")))])
	if ban.get("addressUntil") != null:
		lines[1] += "  •  IP até %s" % day_of(str(ban.addressUntil))
	if ban.get("reason") != null:
		lines.append(str(ban.reason))
	var text := PixelUI.make_label("\n".join(lines), 14, PixelUI.LIGHT_TEXT, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var lift := PixelUI.make_button("Liberar", Vector2(100, 42))
	lift.name = "Lift_%d" % int(ban.get("userId", 0))
	lift.size_flags_horizontal = Control.SIZE_SHRINK_END
	lift.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lift.pressed.connect(_lift.bind(int(ban.get("userId", 0))))
	row.add_child(lift)
	return row


## "2026-12-31T..." as "31/12/2026".
static func day_of(iso: String) -> String:
	var parts := iso.substr(0, 10).split("-")
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else iso


func _say_error(result: Dictionary) -> void:
	Toasts.say(self, str(result.get("error", ErrorText.GENERIC)), PixelUI.ERROR_TEXT)
