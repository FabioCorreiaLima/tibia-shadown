extends Control
## The account's characters, read from the server: pick one and play, or
## create another. The list's cards and the "Novo personagem" panel are in
## ui/scripts/character_select/.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const HUB_SCENE := "res://world/town/hub_world.tscn"
const LOGIN_SCENE := "res://ui/scenes/LoginScreen.tscn"
## From this window width on (in the game's units) the list has two columns.
const TWO_COLUMN_MIN_WIDTH := 680.0
const HINT := "Toque para escolher e clique em Jogar"

## The characters as the server sent them, in the order of the cards.
var players: Array[Dictionary] = []
var _class_ids: Array[String] = []
var _cards: Array[CharacterCard] = []
var _selected := -1
var _modal: PanelContainer
var _grid: GridContainer
var _notice: Label
var _count: Label
var _play_button: Button
var _create_button: Button
## How many characters the account may have, as the server says; 0 before it answers.
var _limit := 0
var _create_panel: CreateCharacterPanel
## True while the chosen character loads: nothing else can be picked.
var _loading := false


func _ready() -> void:
	_build_modal(PixelUI.prepare_screen(self))
	resized.connect(_update_layout)
	_update_layout.call_deferred()
	if not ApiClient.is_logged_in():
		# The game only plays through the server, so without a session the
		# player goes back to sign in.
		get_tree().change_scene_to_file.call_deferred(LOGIN_SCENE)
		return
	load_characters()


# ---------------------------------------------------------------- the window
func _build_modal(safe_area: MarginContainer) -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_area.add_child(center)
	_modal = PixelUI.make_panel(PixelUI.PEACH, Vector2(300.0, 360.0), PixelUI.INK)
	_modal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(_modal)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_modal.add_child(content)
	_build_title(content)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.25, 0.15, 0.19, 0.25)
	content.add_child(divider)
	_build_list(content)
	_build_footer(content)


func _build_title(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	texts.add_child(PixelUI.make_label("Selecione o personagem", 22, PixelUI.INK, false))
	_count = PixelUI.make_label(HINT, 13, PixelUI.MUTED_TEXT, false)
	texts.add_child(_count)
	var close_button := PixelUI.make_button("X", Vector2(40, 40))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_leave)
	row.add_child(close_button)


## The characters, with the message for when there are none above them.
func _build_list(content: VBoxContainer) -> void:
	_notice = PixelUI.make_label("", 14, PixelUI.GOLD, false)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.visible = false
	content.add_child(_notice)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	content.add_child(TouchScroll.new(0, _grid))


func _build_footer(content: VBoxContainer) -> void:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	content.add_child(footer)
	var back_button := PixelUI.make_button("Sair", Vector2(100, 48))
	back_button.pressed.connect(_leave)
	footer.add_child(back_button)
	_create_button = PixelUI.make_button("+ Criar", Vector2(100, 48), true)
	_create_button.pressed.connect(open_create_panel)
	footer.add_child(_create_button)
	_play_button = PixelUI.make_button("Jogar", Vector2(120, 48), true)
	_play_button.disabled = true
	_play_button.pressed.connect(play)
	footer.add_child(_play_button)


func _update_layout() -> void:
	var window := get_viewport_rect().size
	if window.x <= 0.0 or window.y <= 0.0:
		return
	_modal.custom_minimum_size = Vector2(clampf(window.x - 28.0, 270.0, 740.0), clampf(window.y - 36.0, 320.0, 820.0))
	_grid.columns = 2 if window.x >= TWO_COLUMN_MIN_WIDTH else 1


# ---------------------------------------------------------------- the list
## Reads this account's characters from the server.
func load_characters() -> void:
	_show_notice("Carregando seus personagens...")
	var listed: Dictionary = await ApiClient.character.list_all()
	if not listed.get("ok", false):
		_show_players([], [])
		_show_notice("Não foi possível falar com o servidor. Volte e tente de novo.")
		return
	_limit = int(listed.data.get("limit", 0))
	var found: Array[Dictionary] = []
	var class_ids: Array[String] = []
	for player: Dictionary in listed.data.get("items", []):
		var class_id: String = await ApiClient.account.class_for_player(player)
		if class_id.is_empty():
			_show_players([], [])
			_show_notice(ErrorText.NO_ANSWER)
			return
		found.append(player)
		class_ids.append(class_id)
	_show_players(found, class_ids)
	_show_notice("Você ainda não tem personagens. Toque em + Criar." if found.is_empty() else "")


func _show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()


func _show_players(found: Array[Dictionary], class_ids: Array[String]) -> void:
	players = found
	_class_ids = class_ids
	for card in _cards:
		card.queue_free()
	_cards.clear()
	for index in players.size():
		var player_class := load(ClassManager.PLAYER_CLASSES[_class_ids[index]]) as PlayerClass
		var card := CharacterCard.new(str(players[index].get("name", "Personagem")), player_class)
		card.picked.connect(select.bind(index))
		card.picked_twice.connect(play)
		_grid.add_child(card)
		_cards.append(card)
	_count.text = HINT if _limit <= 0 else "Personagens: %d de %d" % [players.size(), _limit]
	_create_button.disabled = is_full()
	# Keeps the choice when the list is read again.
	select(_selected if _selected >= 0 and _selected < players.size() else mini(0, players.size() - 1))


## True when the account has no room for another character.
func is_full() -> bool:
	return _limit > 0 and players.size() >= _limit


## Marks a card; -1 is none.
func select(index: int) -> void:
	if _loading:
		return
	_selected = index
	for i in _cards.size():
		_cards[i].set_selected(i == index)
	_play_button.disabled = index < 0


## Loads the chosen character's save from the server and enters the town.
func play() -> void:
	if _selected < 0 or _loading:
		return
	_loading = true
	var player := players[_selected]
	var class_id := _class_ids[_selected]
	_play_button.disabled = true
	_say("Carregando personagem do servidor...", PixelUI.LIGHT_TEXT)
	ApiClient.select_player(player)
	ClassManager.set_class(class_id)
	var synced: Dictionary = await ApiClient.character.sync(class_id)
	if not synced.get("ok", false):
		_loading = false
		_play_button.disabled = false
		_say("Não foi possível carregar o personagem: %s" % str(synced.get("error", "")), PixelUI.ERROR_TEXT)
		return
	SaveManager.set_player_name(str(player.get("name", "")))
	get_tree().change_scene_to_file(HUB_SCENE)


# ---------------------------------------------------------------- new character
func open_create_panel() -> void:
	if _loading or is_full() or is_instance_valid(_create_panel):
		return
	_create_panel = CreateCharacterPanel.new()
	_create_panel.message.connect(_say)
	_create_panel.created.connect(_on_created)
	add_child(_create_panel)


## Reads the list again and marks the new character.
func _on_created(player_id: int) -> void:
	await load_characters()
	for index in players.size():
		if int(players[index].get("id", 0)) == player_id:
			select(index)


func _say(text: String, color: Color) -> void:
	Toasts.say(self, text, color)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if _loading:
		return
	if not ApiClient.account.can_resume():
		_sign_out()
	elif not has_node("ConfirmDialog"):
		ConfirmDialog.ask(self, "Sair da conta", "Para voltar, você vai precisar da senha de novo.", "Sair", _sign_out)


func _sign_out() -> void:
	ApiClient.logout()
	get_tree().change_scene_to_file(LOGIN_SCENE)
