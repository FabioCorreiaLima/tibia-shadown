class_name HuntStatisticsWindow
extends CanvasLayer
## The hunt in numbers: totals, the damage of each spell, the monsters that
## fell and who hurt the character the most.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")
const StarRow = preload("res://ui/scenes/spell_star_row.gd")
const PICTURE := 40.0
const SPELL_BAR := Color("#D9A93A")
const HURT_BAR := Color("#B8323A")
## Lines of each table; the rest hardly counted.
const MOST_LINES := 12

var _statistics: HuntStatistics
## The spells of the hunt and their stars.
var _book: StageSpellBook
var _list: VBoxContainer


## Puts the button that opens this window over `menu` at this place of its
## column. Outside a hunt there is nothing to show and no button.
static func add_button(menu: CanvasLayer, column: Container, place: int) -> void:
	var statistics := HuntStatistics.of_stage(menu.get_tree())
	if statistics == null:
		return
	var button := PixelUI.make_button("Estatísticas", LegacyMenuLayout.BUTTON_SIZE)
	button.name = "StatisticsButton"
	ArtIcons.on_button(button, "ranking")
	button.pressed.connect(func() -> void: menu.add_child(HuntStatisticsWindow.new(statistics)))
	column.add_child(button)
	column.move_child(button, place)


func _init(statistics: HuntStatistics) -> void:
	_statistics = statistics
	name = "HuntStatisticsWindow"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var spells := get_tree().get_first_node_in_group(Groups.STAGE_CHARGE)
	_book = spells.spell_book if spells != null else null
	var shell := ModalShell.build(self, "Estatísticas", queue_free)
	var scroll := TouchScroll.new(8)
	(shell["body"] as Container).add_child(scroll)
	_list = scroll.content
	_add_totals()
	_add_spells()
	_add_support()
	_add_kills()
	_add_table("Quem mais te feriu", _statistics.taken_from, func(monster: String) -> Array:
		return [_statistics.pictures.get(monster), monster])
	_add_table("Dano recebido por elemento", _statistics.taken_as, func(element: int) -> Array:
		return [null, Elements.NAMES[element] if element >= 0 else "Sem elemento"])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _add_totals() -> void:
	var damage := HuntStatistics.total(_statistics.dealt)
	_add_title("Resumo")
	for line: Array in [
		["Dano causado", damage],
		["Dano por segundo", damage / maxf(_statistics.seconds, 1.0)],
		["Dano recebido", HuntStatistics.total(_statistics.taken_from)],
		["Vida recuperada", _statistics.healed],
		["Inimigos abatidos", HuntStatistics.total(_statistics.kills)],
	]:
		var row := HBoxContainer.new()
		var label := PixelUI.make_label(line[0], 15, PixelUI.LIGHT_TEXT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(_number(line[1]))
		_list.add_child(row)


func _add_spells() -> void:
	_add_title("Dano de cada ataque")
	var whole := HuntStatistics.total(_statistics.dealt)
	if whole <= 0.0:
		_add_nothing()
	for source: String in HuntStatistics.ranked(_statistics.dealt):
		var spell: SpellData = _book.spell_named(source) if _book != null else null
		var icon := spell.icon if spell != null else _weapon_icon()
		var title := "Ataque da arma" if source == EntityBase.WEAPON else source
		if spell != null:
			title = SpellText.title(spell)
		var details := _add_bar(icon, title, _statistics.dealt[source], whole, SPELL_BAR)
		if spell != null and _book.rank(source) > 0:
			details.add_child(_make_stars(spell))


func _weapon_icon() -> Texture2D:
	var weapon := ItemIcons.of(str(PlayerInventory.equipment.get("weapon", "")))
	return weapon if weapon != null else ArtIcons.texture("forge")


func _make_stars(spell: SpellData) -> StarRow:
	var stars := StarRow.new()
	stars.setup(_book.rank(spell.spell_name), 0, (spell.evolves_from if spell.is_supreme() else spell).max_stars())
	stars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return stars


func _add_support() -> void:
	var spells: Array[SpellData] = []
	if _book != null:
		spells = _book.learned_spells(true)
	if spells.is_empty():
		return
	_add_title("Suporte")
	for spell in spells:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(PixelUI.make_icon(spell.icon, PICTURE))
		var details := VBoxContainer.new()
		details.add_child(PixelUI.make_label(spell.display_name, 15, PixelUI.LIGHT_TEXT))
		details.add_child(_make_stars(spell))
		row.add_child(details)
		_list.add_child(row)


func _add_kills() -> void:
	_add_title("Abates")
	if _statistics.kills.is_empty():
		_add_nothing()
	var grid := HFlowContainer.new()
	grid.name = "Kills"
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_list.add_child(grid)
	for monster: String in HuntStatistics.ranked(_statistics.kills):
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 92.0
		cell.add_child(PixelUI.make_icon(_statistics.pictures.get(monster), 52.0))
		cell.add_child(PixelUI.make_label("%dx %s" % [int(_statistics.kills[monster]), monster], 13, PixelUI.LIGHT_TEXT, true))
		grid.add_child(cell)


## One line per key, the largest first. `describe` turns the key into [picture or null, name].
func _add_table(title: String, amounts: Dictionary, describe: Callable) -> void:
	_add_title(title)
	var whole := HuntStatistics.total(amounts)
	if whole <= 0.0:
		_add_nothing()
	for key: Variant in HuntStatistics.ranked(amounts).slice(0, MOST_LINES):
		var about: Array = describe.call(key)
		_add_bar(about[0], about[1], amounts[key], whole, HURT_BAR)


## A picture, the name with the amount, and a bar with its share of the whole.
## Returns the column of the name, for more details.
func _add_bar(picture: Texture2D, title: String, amount: float, whole: float, color: Color) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if picture != null:
		row.add_child(PixelUI.make_icon(picture, PICTURE))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 2)
	row.add_child(details)
	var heading := HBoxContainer.new()
	var label := PixelUI.make_label(title, 15, PixelUI.LIGHT_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(label)
	heading.add_child(_number(amount))
	details.add_child(heading)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = amount / whole
	PixelUI.style_progress_bar(bar, color)
	HudParts.centered_over(bar, HudParts.outlined_label(12, Color.WHITE)).text = "%.1f%%" % (amount / whole * 100.0)
	details.add_child(bar)
	_list.add_child(row)
	return details


func _add_title(text: String) -> void:
	_list.add_child(PixelUI.make_label(text, 17, PixelUI.GOLD, true))


func _add_nothing() -> void:
	_list.add_child(PixelUI.make_label("Nada desta vez.", 14, PixelUI.MUTED_TEXT, true))


static func _number(amount: float) -> Label:
	var label := PixelUI.make_label(grouped(roundi(amount)), 15, PixelUI.GOLD)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


## 12345 is "12.345".
static func grouped(amount: int) -> String:
	var digits := str(amount)
	var text := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			text += "."
		text += digits[i]
	return text
