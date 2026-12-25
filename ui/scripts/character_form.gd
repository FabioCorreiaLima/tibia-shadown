extends VBoxContainer
## The "create your character" part of the sign-up screen and of the
## character screen: name, world and one of the four vocations, drawn in
## the game's own style.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

## Vocations shown, in order, with the class file that has their sprite.
const VOCATIONS := ["knight", "paladin", "sorcerer", "druid"]

var name_field: LineEdit
var world_option: OptionButton
var selected_class := "knight"

var _world_box: VBoxContainer
var _description: Label
var _grid: GridContainer
var _cards := {}
var _servers: Array = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build()


func _build() -> void:
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 4)
	add_child(name_box)
	name_box.add_child(PixelUI.make_label("Nome do personagem", 15, PixelUI.INK, false))
	name_field = LineEdit.new()
	name_field.placeholder_text = "De 3 a 29 letras"
	name_field.max_length = 29
	PixelUI.style_line_edit(name_field)
	name_box.add_child(name_field)

	_world_box = VBoxContainer.new()
	_world_box.add_theme_constant_override("separation", 4)
	add_child(_world_box)
	_world_box.add_child(PixelUI.make_label("Mundo", 15, PixelUI.INK, false))
	world_option = OptionButton.new()
	world_option.custom_minimum_size = Vector2(0, 44)
	world_option.add_theme_font_size_override("font_size", 15)
	world_option.add_item("Carregando mundos...")
	world_option.disabled = true
	_world_box.add_child(world_option)

	add_child(PixelUI.make_label("Selecione uma das quatro vocações", 14, PixelUI.MUTED_TEXT, false))
	_description = PixelUI.make_label("", 14, PixelUI.GOLD, false)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size = Vector2(0, 40)
	add_child(_description)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)
	for class_id in VOCATIONS:
		_grid.add_child(_make_card(class_id))
	select_vocation(selected_class)


func _make_card(class_id: String) -> TapCard:
	var player_class := load(ClassManager.PLAYER_CLASSES[class_id]) as PlayerClass
	var card := TapCard.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 104)
	card.tapped.connect(select_vocation.bind(class_id))
	_cards[class_id] = card
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	box.add_child(PixelUI.make_icon(player_class.portrait(), 56.0))
	box.add_child(PixelUI.make_label(player_class.title, 15, PixelUI.INK, true))
	TapCard.let_taps_through(card)
	return card


## 2 cards per row on a phone, 4 in a row on a wide sign-up form.
func set_columns(columns: int) -> void:
	if _grid != null:
		_grid.columns = columns


func select_vocation(class_id: String) -> void:
	if not _cards.has(class_id):
		return
	selected_class = class_id
	for id in _cards:
		var on: bool = id == class_id
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#4A3618") if on else PixelUI.PEACH_CARD
		style.border_color = PixelUI.GOLD if on else PixelUI.GOLD_LINE
		style.set_border_width_all(4 if on else 2)
		style.set_corner_radius_all(8)
		style.set_content_margin_all(6.0)
		(_cards[id] as PanelContainer).add_theme_stylebox_override("panel", style)
	var player_class := load(ClassManager.PLAYER_CLASSES[class_id]) as PlayerClass
	if player_class != null:
		_description.text = "%s: %s" % [player_class.title, player_class.description]


## Fills the world list from the server. With no worlds on the server the
## list is hidden and the character is created without one.
func load_worlds() -> void:
	var result: Dictionary = await ApiClient.account.list_servers()
	world_option.clear()
	_servers = []
	if result.get("ok", false):
		for server in result.data.get("items", []):
			_servers.append(server)
			world_option.add_item(str(server.get("name", "Mundo")))
	world_option.disabled = _servers.is_empty()
	_world_box.visible = not _servers.is_empty()


func character_name() -> String:
	return name_field.text.strip_edges()


## The chosen world's id, or 0 when there is none to choose.
func server_id() -> int:
	var index := world_option.selected
	if _servers.is_empty() or index < 0 or index >= _servers.size():
		return 0
	return int(_servers[index].get("id", 0))


## Returns what is wrong with the form, or an empty text when it is fine.
func problem() -> String:
	var char_name := character_name()
	if char_name.length() < 3 or char_name.length() > 29:
		return "O nome do personagem precisa ter de 3 a 29 letras."
	var regex := RegEx.create_from_string("^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ' -]*$")
	if regex.search(char_name) == null:
		return "Use só letras, espaços, apóstrofo e hífen no nome."
	return ""
