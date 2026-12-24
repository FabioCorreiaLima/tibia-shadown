class_name ItemFilter
extends VBoxContainer
## A search by name over two lists, side by side, that choose the kind of item
## and the class that wears it. Used by the shops, the catalogue and the players' market.

signal changed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const EVERY_TYPE := "Todos os tipos"
const EVERY_CLASS := "Todas as classes"

var _search: LineEdit
var _choices := HBoxContainer.new()
var _types: OptionButton
var _vocations: OptionButton


## Only the kinds of these items are offered, so no choice is empty.
func _init(item_ids: Array[String]) -> void:
	name = "ItemFilter"
	add_theme_constant_override("separation", 8)
	var search_row := PixelUI.make_search("Item", "Nome do item", func(_text: String) -> void: changed.emit())
	_search = search_row.get_node("ItemSearch")
	add_child(search_row)
	_choices.add_theme_constant_override("separation", 8)
	add_child(_choices)
	_types = _add_choice("TypeFilter", EVERY_TYPE)
	var present := {}
	for item_id in item_ids:
		present[str(ItemDatabase.get_item(item_id).get("type", ""))] = true
	for category: String in ItemDatabase.CATEGORIES:
		var kinds := ItemDatabase.TYPE_NAMES.keys().filter(func(kind: String) -> bool:
			return present.has(kind) and ItemDatabase.category_of_type(kind) == category)
		if kinds.is_empty():
			continue
		_types.add_separator(ItemDatabase.CATEGORIES[category])
		for kind: String in kinds:
			_add_option(_types, ItemDatabase.TYPE_NAMES[kind], kind)
	_vocations = _add_choice("ClassFilter", EVERY_CLASS)
	for vocation: String in ItemDatabase.VOCATION_NAMES:
		_add_option(_vocations, ItemDatabase.VOCATION_NAMES[vocation], vocation)


func search() -> String:
	return _search.text.strip_edges()


## The chosen kind of item (see ItemDatabase.TYPE_NAMES), or "" for all.
func type() -> String:
	return str(_types.get_selected_metadata())


## The chosen class (see ItemDatabase.VOCATION_NAMES), or "" for all.
func vocation() -> String:
	return str(_vocations.get_selected_metadata())


func accepts(item_id: String) -> bool:
	if not search().is_empty() and not str(ItemDatabase.get_item(item_id).get("name", "")).containsn(search()):
		return false
	if not type().is_empty() and str(ItemDatabase.get_item(item_id).get("type", "")) != type():
		return false
	return vocation().is_empty() or ItemDatabase.is_worn_by(item_id, vocation())


## Chooses from the code, as a tap would.
func choose(kind: String, wearer: String = "", text: String = "") -> void:
	_search.text = text
	_select(_types, kind)
	_select(_vocations, wearer)
	changed.emit()


func _add_choice(choice_name: String, everything: String) -> OptionButton:
	var choice := OptionButton.new()
	choice.name = choice_name
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.custom_minimum_size = Vector2(0, 44)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_theme_font_size_override("font_size", 15)
	# Rows a finger can hit, on the same dark card as the rest.
	choice.get_popup().add_theme_constant_override("v_separation", 14)
	choice.get_popup().add_theme_stylebox_override("panel", FantasySkin.card_style())
	_add_option(choice, everything, "")
	choice.item_selected.connect(func(_index: int) -> void: changed.emit())
	_choices.add_child(choice)
	return choice


static func _add_option(choice: OptionButton, text: String, value: String) -> void:
	choice.add_item(text)
	choice.set_item_metadata(-1, value)


static func _select(choice: OptionButton, value: String) -> void:
	for i in choice.item_count:
		if choice.get_item_metadata(i) == value:
			choice.select(i)
			return
