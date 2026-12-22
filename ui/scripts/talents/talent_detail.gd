class_name TalentDetail
extends VBoxContainer
## The card under the talent tree: what the marked talent gives, what it
## costs and why it can or can't be taken now.

signal acquire_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const GOLD_TEXT := Color("#E9C46A")
const GREEN_TEXT := Color("#8EE08A")

var _icon: TextureRect
var _title: Label
var _cost: Label
var _description: Label
var _status: Label
var _button: Button


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(44, 44)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_icon)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	_title = PixelUI.make_label("", 16, PixelUI.INK, false)
	titles.add_child(_title)
	_cost = PixelUI.make_label("", 12, GOLD_TEXT, false)
	titles.add_child(_cost)
	_description = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	add_child(_description)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	add_child(footer)
	_status = PixelUI.make_label("", 12, PixelUI.INK, false)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	_button = PixelUI.make_button("Adquirir", Vector2(110, 36), true)
	_button.name = "AcquireButton"
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.pressed.connect(acquire_pressed.emit)
	footer.add_child(_button)


## reason: why it can't be taken, from TalentTree.block_reason ("" = it can).
func show_talent(talent: Dictionary, reason: String) -> void:
	_icon.texture = TalentTree.icon_for(str(talent["id"]))
	_title.text = str(talent["title"])
	_description.text = str(talent["desc"])
	_cost.text = "%s  ·  Nível %d" % [PixelUI.count_text(int(talent["cost"]), "ponto", "pontos"), int(talent["level"])]
	_button.text = "Adquirido" if reason == "owned" else "Adquirir"
	_button.disabled = not reason.is_empty()
	match reason:
		"owned":
			_show_status("Adquirido", GOLD_TEXT)
		"parent":
			_show_status("Precisa de %s" % str(TalentTree.get_node_def(str(talent["parent"])).get("title", "")), PixelUI.MUTED_TEXT)
		"level":
			_show_status("Requer nível %d" % int(talent["level"]), PixelUI.ERROR_TEXT)
		"points":
			_show_status("Pontos insuficientes", PixelUI.MUTED_TEXT)
		_:
			_show_status("Disponível", GREEN_TEXT)


func _show_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
