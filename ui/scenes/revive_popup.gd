extends CanvasLayer
## Shown in the middle of the screen when the player falls in a stage. A
## countdown runs while the game is paused; the player can get back up once
## per stage or give up, and when the count ends the stage is lost.

signal revived
signal gave_up

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SECONDS := 7.0

var _left := SECONDS
var _count: Label
var _done := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.45)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PixelUI.make_panel(PixelUI.PEACH, Vector2(320, 0), PixelUI.GOLD_LINE)
	panel.name = "RevivePanel"
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(PixelUI.make_label("Reviver", 24, PixelUI.GOLD, true))
	_count = PixelUI.make_label(str(int(SECONDS)), 56, PixelUI.INK, true)
	_count.name = "Countdown"
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_count.add_theme_constant_override("outline_size", 8)
	v.add_child(_count)
	v.add_child(PixelUI.make_label("Escolha uma opção para reviver!", 14, PixelUI.INK, true))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var revive := PixelUI.make_button("Reviver", Vector2(128, 44), true)
	revive.name = "ReviveButton"
	revive.pressed.connect(_on_revive)
	row.add_child(revive)
	var quit := PixelUI.make_button("Desistir", Vector2(112, 44))
	quit.name = "GiveUpButton"
	quit.pressed.connect(_on_give_up)
	row.add_child(quit)
	v.add_child(PixelUI.make_label("Você pode reviver uma vez por fase.", 12, PixelUI.MUTED_TEXT, true))


func _process(delta: float) -> void:
	if _done:
		return
	_left -= delta
	_count.text = str(maxi(ceili(_left), 0))
	if _left <= 0.0:
		_on_give_up()


func _on_revive() -> void:
	if _done:
		return
	_done = true
	revived.emit()
	queue_free()


func _on_give_up() -> void:
	if _done:
		return
	_done = true
	gave_up.emit()
	queue_free()
