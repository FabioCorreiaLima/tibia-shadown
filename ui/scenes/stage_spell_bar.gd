extends HFlowContainer
## The spells learned in this stage, one small slot each, shown at the top of
## the screen under the portrait: the icon, its rank, a shade that drains and
## the seconds left while the spell recharges.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT := 31.0

var book: StageSpellBook
var _shades: Dictionary = {}
var _timers: Dictionary = {}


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
	for c in get_children():
		c.queue_free()
	_shades.clear()
	_timers.clear()
	for key in book.order:
		var spell: SpellData = book._source[key]
		var slot := Panel.new()
		slot.name = "Spell_" + str(key).replace(" ", "_")
		slot.custom_minimum_size = Vector2(SLOT, SLOT)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color("#14110E")
		frame.border_color = PixelUI.GOLD_LINE
		frame.set_border_width_all(2)
		frame.set_corner_radius_all(4)
		slot.add_theme_stylebox_override("panel", frame)
		add_child(slot)
		if spell.icon != null:
			var icon := PixelUI.make_icon(spell.icon, SLOT - 4)
			icon.position = Vector2(2, 2)
			icon.size = Vector2(SLOT - 4, SLOT - 4)
			slot.add_child(icon)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.position = Vector2(2, 2)
		shade.size = Vector2(SLOT - 4, 0)
		slot.add_child(shade)
		_shades[key] = shade
		var secs := _outlined_label(13, Color.WHITE)
		secs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		secs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		secs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(secs)
		_timers[key] = secs
		var rank := _outlined_label(10, Color("#FFE9A0"))
		rank.text = str(book.rank(key))
		rank.position = Vector2(SLOT - 10, SLOT - 15)
		slot.add_child(rank)


func _outlined_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	PixelUI.outline(label, 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _process(_delta: float) -> void:
	if book == null:
		return
	for key in _shades.keys():
		var left := book.cooldown_fraction(key)
		var shade: ColorRect = _shades[key]
		var h := (SLOT - 4) * left
		shade.size = Vector2(SLOT - 4, h)
		shade.position = Vector2(2, 2 + (SLOT - 4) - h)
		var secs: Label = _timers[key]
		var remaining := book.cooldown_seconds(key)
		secs.text = str(ceili(remaining)) if remaining > 0.05 else ""
