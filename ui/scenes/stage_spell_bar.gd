extends HFlowContainer
## The spells learned in this stage, one small slot each, shown at the top of
## the screen under the portrait: the icon, its rank, a shade that drains and
## the seconds left while the spell recharges.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT := 31.0
const BORDER := 2
const INSIDE := SLOT - BORDER * 2

var book: StageSpellBook
var _shades: Dictionary[String, ColorRect] = {}
var _timers: Dictionary[String, Label] = {}


func _init() -> void:
	name = "SpellBar"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(spell_book: StageSpellBook) -> void:
	book = spell_book
	book.spells_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	PixelUI.clear(self)
	_shades.clear()
	_timers.clear()
	for spell_name in book.learned():
		add_child(_make_slot(spell_name))


func _make_slot(spell_name: String) -> Panel:
	var slot := Panel.new()
	slot.name = "Spell_" + spell_name.replace(" ", "_")
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_theme_stylebox_override("panel", _slot_frame())
	var picture := book.spell_named(spell_name).icon
	if picture != null:
		var icon := PixelUI.make_icon(picture, INSIDE)
		icon.position = Vector2(BORDER, BORDER)
		icon.size = Vector2(INSIDE, INSIDE)
		slot.add_child(icon)
	_shades[spell_name] = _add_shade(slot)
	_timers[spell_name] = _add_label(slot, 13, Color.WHITE)
	var rank := _add_label(slot, 10, Color("#FFE9A0"))
	rank.text = str(book.rank(spell_name))
	rank.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	rank.position = Vector2(SLOT - 10, SLOT - 15)
	return slot


static func _slot_frame() -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#14110E")
	frame.border_color = PixelUI.GOLD_LINE
	frame.set_border_width_all(BORDER)
	frame.set_corner_radius_all(4)
	return frame


## Covers the icon while the spell recharges.
static func _add_shade(slot: Control) -> ColorRect:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(shade)
	return shade


## A text in the middle of the slot.
static func _add_label(slot: Control, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	PixelUI.outline(label, 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return label


func _process(_delta: float) -> void:
	if book == null:
		return
	for spell_name in _shades:
		var height := INSIDE * book.cooldown_fraction(spell_name)
		_shades[spell_name].size = Vector2(INSIDE, height)
		_shades[spell_name].position = Vector2(BORDER, BORDER + INSIDE - height)
		var remaining := book.cooldown_seconds(spell_name)
		_timers[spell_name].text = str(ceili(remaining)) if remaining > 0.05 else ""
