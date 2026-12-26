class_name AwayPanel
extends PanelContainer
## What the player sees while the character trains or hunts offline: the clock,
## what was earned so far and the button to come back. Only this player sees it.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

signal back_pressed

var _title: Label
var _clock: Label
var _gains: Label
var _note: Label
var _back: Button


func _init() -> void:
	name = "AwayPanel"
	visible = false
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size.x = 320
	add_theme_stylebox_override("panel", FantasySkin.card_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_title = _line(column, "AwayTitle", 18, PixelUI.GOLD)
	_clock = _line(column, "AwayClock", 30, PixelUI.LIGHT_TEXT)
	_gains = _line(column, "AwayGains", 15, PixelUI.LIGHT_TEXT)
	_note = _line(column, "AwayNote", 13, PixelUI.MUTED_TEXT)
	_back = Button.new()
	_back.name = "AwayBack"
	_back.text = "Voltar e receber"
	_back.custom_minimum_size = Vector2(0, 46)
	FantasySkin.apply_button(_back, "green", 16)
	_back.pressed.connect(back_pressed.emit)
	column.add_child(_back)


func _line(column: VBoxContainer, line_name: String, font_size: int, color: Color) -> Label:
	var label := PixelUI.make_label("", font_size, color, true)
	label.name = line_name
	column.add_child(label)
	return label


## Writes the state ApiClient has now; `busy` while the server is asked.
func show_state(busy: bool) -> void:
	visible = ApiClient.idle.is_away()
	if not visible:
		return
	var stage_id := ApiClient.idle.stage_id()
	var seconds := int(ApiClient.idle.seconds_away())
	var most := int(ApiClient.idle.rule("maxHours")) * 3600
	_title.text = "Treinando" if stage_id.is_empty() else "Caçando offline: %s" % StageRegistry.title_of(stage_id)
	_clock.text = clock_text(seconds)
	_gains.text = _gains_text(stage_id, seconds)
	_note.text = "Tempo máximo: não rende mais. Volte para receber." if seconds >= most \
		else "Pode fechar o jogo: continua contando até %d horas." % (most / 3600)
	_back.disabled = busy


func _gains_text(stage_id: String, seconds: int) -> String:
	var least := int(ApiClient.idle.rule("minMinutes"))
	if seconds < least * 60:
		return "Começa a render depois de %d minutos." % least
	var gains := ApiClient.idle.gains()
	if stage_id.is_empty():
		return "+%s" % PixelUI.count_text(gains["training"], "ponto de treino", "pontos de treino")
	return "+%d de experiência, +%d de ouro e itens da fase" % [gains["experience"], gains["gold"]]


## 5025 -> "01:23:45".
static func clock_text(seconds: int) -> String:
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]
