class_name DuelArenaHud
extends CanvasLayer
## Over the arena: the life of both, the clock, the spells and the result.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const TOP := 104.0
## Room for the thumbs under the arena when the screen stands up.
const BOTTOM := 184.0
const SHORTCUTS := [[KEY_SPACE, "Espaço"], [KEY_1, "1"], [KEY_2, "2"], [KEY_3, "3"], [KEY_4, "4"]]
const LOW_LIFE := 0.3
const GIVE_UP := "Desistir"
const SURE := "Certeza?"
const SURE_SECONDS := 3.0

signal spell_wanted(key: String)
signal gave_up
signal left

var buttons: Dictionary = {}    # spell key -> ArenaSpellButton
var _bars: Array[ProgressBar] = []
var _numbers: Array[Label] = []
var _clock: Label
var _center: Label
var _controls: Control


func setup(arena: Dictionary) -> void:
	layer = 5
	var margin := MarginContainer.new()
	margin.name = "Hud"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.set_script(PixelUI.SAFE_AREA_SCRIPT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_build_top(arena))
	_center = PixelUI.make_label("", 40, PixelUI.GOLD, true)
	_center.name = "Countdown"
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.add_theme_color_override("font_outline_color", Color("#1A0B05"))
	_center.add_theme_constant_override("outline_size", 10)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_center)
	_controls = _build_controls(arena)
	column.add_child(_controls)


func _build_top(arena: Dictionary) -> Control:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", FantasySkin.card_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	top.add_child(row)
	var own := int(arena["you"]) - 1
	for i in 2:
		var side := _build_side(arena["fighters"][i], i == own)
		row.add_child(side)
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(middle)
	row.move_child(middle, 1)
	_clock = PixelUI.make_label("2:00", 22, PixelUI.GOLD, true)
	_clock.name = "Clock"
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	middle.add_child(_clock)
	var quit := PixelUI.make_button(GIVE_UP, Vector2(84, 32))
	quit.name = "GiveUp"
	quit.focus_mode = Control.FOCUS_NONE
	quit.pressed.connect(_on_give_up_pressed.bind(quit))
	middle.add_child(quit)
	return top


## Giving up loses the fight, so it takes two taps.
func _on_give_up_pressed(button: Button) -> void:
	if button.text == SURE:
		gave_up.emit()
		return
	button.text = SURE
	get_tree().create_timer(SURE_SECONDS).timeout.connect(func() -> void:
		if is_instance_valid(button):
			button.text = GIVE_UP
	)


func _build_side(fighter: Dictionary, is_own: bool) -> VBoxContainer:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	side.add_child(row)
	row.add_child(Outfits.portrait(fighter["vocation"], ApiClient.outfit_catalog, str(fighter.get("outfit", "")), 40.0))
	var title := PixelUI.make_label("%s\nNível %d" % [fighter["name"], fighter["level"]], 16, PixelUI.GOLD if is_own else PixelUI.LIGHT_TEXT, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	row.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "Life_%d" % (_bars.size() + 1)
	bar.show_percentage = false
	PixelUI.style_progress_bar(bar, PixelUI.GREEN)
	side.add_child(bar)
	var number := PixelUI.make_label("", 16, Color.WHITE, true)
	number.add_theme_color_override("font_outline_color", Color.BLACK)
	number.add_theme_constant_override("outline_size", 4)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.append(bar)
	_numbers.append(number)
	return side


## The attack under the right thumb, with the four spells over it.
func _build_controls(arena: Dictionary) -> Control:
	var controls := VBoxContainer.new()
	controls.name = "Spells"
	controls.size_flags_horizontal = Control.SIZE_SHRINK_END
	controls.add_theme_constant_override("separation", 8)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(row)
	var own: Dictionary = arena["fighters"][int(arena["you"]) - 1]
	var spells: Array = own["spells"]
	for i in mini(spells.size(), SHORTCUTS.size()):
		var is_attack := i == 0
		var button := ArenaSpellButton.new(spells[i], own["vocation"], 88.0 if is_attack else 56.0, SHORTCUTS[i][0], SHORTCUTS[i][1])
		button.wanted.connect(spell_wanted.emit)
		buttons[button.key] = button
		if is_attack:
			button.size_flags_horizontal = Control.SIZE_SHRINK_END
			controls.add_child(button)
		else:
			row.add_child(button)
	return controls


func show_state(state: Dictionary) -> void:
	for i in 2:
		var fighter: Dictionary = state["fighters"][i]
		_bars[i].max_value = fighter["max"]
		_bars[i].value = fighter["hp"]
		_numbers[i].text = str(int(fighter["hp"]))
		PixelUI.style_progress_bar(_bars[i], PixelUI.RED if fighter["hp"] < fighter["max"] * LOW_LIFE else PixelUI.GREEN)
	var seconds := ceili(float(state["left"]))
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	var to_start := float(state["to_start"])
	_center.text = str(ceili(to_start)) if to_start > 0.0 else ("Lutem!" if state["left"] > state["total"] - 1.0 else "")


func show_result(end: Dictionary, own_side: int) -> void:
	_controls.visible = false
	_center.text = ""
	for button: ArenaSpellButton in buttons.values():
		button.let_go()
	var window := CanvasLayer.new()
	window.name = "ArenaResult"
	window.layer = 11
	add_child(window)
	var shell := ModalShell.build(window, "Resultado", left.emit, Vector2(400, 360))
	var body: VBoxContainer = shell["body"]
	(shell["back_button"] as Button).text = "Voltar à cidade"
	var won := int(end.get("winner", 0)) == own_side
	var trophy := PixelUI.make_icon(ArtIcons.texture("ranking" if won else "duel"), 72.0)
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(trophy)
	var lines := result_lines(end, own_side)
	body.add_child(PixelUI.make_label(lines[0], 24, PixelUI.GOLD if won else PixelUI.LIGHT_TEXT, true))
	for line in lines.slice(1):
		body.add_child(PixelUI.make_label(line, 16, PixelUI.LIGHT_TEXT, true))


## How it ended for this side, then why, then what it pays.
static func result_lines(end: Dictionary, own_side: int) -> PackedStringArray:
	if bool(end.get("lost", false)):
		return PackedStringArray(["Conexão perdida", "Quem perde a conexão no meio da luta perde a luta."])
	var winner := int(end.get("winner", 0))
	var won := winner == own_side
	var lines := PackedStringArray(["Empate" if winner == 0 else ("Você venceu!" if won else "Você perdeu")])
	match str(end.get("reason", "")):
		"time":
			lines.append("O tempo acabou e a vida ficou igual." if winner == 0 else "O tempo acabou. Vence quem tem mais vida.")
		"left":
			lines.append("O outro jogador saiu da luta." if won else "Você saiu da luta.")
	if not bool(end.get("counted", false)):
		lines.append("Esta luta não contou para a temporada.")
	elif winner == 0:
		lines.append("+%d ponto na temporada" % int(end["points"].get("draw", 1)))
	elif won:
		lines.append("+%d pontos na temporada e %d de ouro" % [int(end["points"].get("win", 3)), int(end.get("gold", 0))])
	else:
		lines.append("Você não perde pontos, itens nem ouro.")
	return lines
