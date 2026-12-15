extends CanvasLayer
## The spells learned in this stage, one slot each: the icon, its rank, a
## shade over the icon and a small bar under it that fill back up while the
## spell recharges.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT := 46.0

var book: StageSpellBook
var _row: HBoxContainer
var _shades: Dictionary = {}
var _bars: Dictionary = {}


func setup(spell_book: StageSpellBook) -> void:
	book = spell_book
	layer = 5
	var anchor := MarginContainer.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	anchor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.add_theme_constant_override("margin_bottom", 150)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	_row = HBoxContainer.new()
	_row.name = "SpellBar"
	_row.add_theme_constant_override("separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_row)
	book.spells_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in _row.get_children():
		c.queue_free()
	_shades.clear()
	_bars.clear()
	for key in book.order:
		var spell: SpellData = book._source[key]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(SLOT, SLOT)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(slot)
		if spell.icon != null:
			var icon := PixelUI.make_icon(spell.icon, SLOT)
			icon.set_anchors_preset(Control.PRESET_FULL_RECT)
			slot.add_child(icon)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.position = Vector2(3, 3)
		shade.size = Vector2(SLOT - 6, 0)
		slot.add_child(shade)
		_shades[key] = shade
		var rank := Label.new()
		rank.text = str(book.rank(key))
		rank.add_theme_font_size_override("font_size", 14)
		rank.add_theme_color_override("font_color", Color("#FFE9A0"))
		rank.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		rank.add_theme_constant_override("outline_size", 4)
		rank.position = Vector2(SLOT - 14, SLOT - 21)
		slot.add_child(rank)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(SLOT, 6)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		PixelUI.style_progress_bar(bar, PixelUI.GOLD)
		col.add_child(bar)
		_bars[key] = bar
		_row.add_child(col)


func _process(_delta: float) -> void:
	if book == null:
		return
	for key in _shades.keys():
		var left := book.cooldown_fraction(key)
		var shade: ColorRect = _shades[key]
		var h := (SLOT - 6) * left
		shade.size = Vector2(SLOT - 6, h)
		shade.position = Vector2(3, 3 + (SLOT - 6) - h)
		(_bars[key] as ProgressBar).value = 1.0 - left
