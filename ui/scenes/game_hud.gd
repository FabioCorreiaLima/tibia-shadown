extends CanvasLayer
## Top of the screen in a stage, in the spirit of mobile hunting games:
##  [portrait] [life bar        ] [  timer  ]
##             [atk  def  speed ] [gold kills]
##             [spells + recharge][gems      ]
##  [ wide spell charge bar      stage level ]
##  [hearts]                  [speed] [ pause ]
## Each part is in ui/scripts/game_hud/; here they are put together and
## connected to the stage.

## The stage listens and opens its pause menu.
signal pause_requested

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

const HEART_SIZE := Vector2(26, 26)
const BUTTON_SIZE := Vector2(50, 46)

var pause_button: Button
var _hearts := HudParts.passive(HBoxContainer.new(), 4)
var _player_panel := HudPlayerPanel.new()
var _stage_panel := HudStagePanel.new()
var _charge_bar := HudChargeBar.new()


func _ready() -> void:
	_build()
	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as PlayerBase
	if player != null:
		_player_panel.show_player(player)
	_stage_panel.show_time_of(get_tree().get_first_node_in_group(Groups.ARENA_TIME_MANAGER) as ArenaTimeManager)
	_connect_stage_charge()


func _build() -> void:
	var root := HudParts.passive(PixelUI.add_hud_column(self), 6)
	root.name = "HudRoot"
	var top := HudParts.passive(HBoxContainer.new(), 6)
	root.add_child(top)
	top.add_child(_player_panel)
	top.add_child(_stage_panel)
	root.add_child(_charge_bar)

	pause_button = _button("PauseButton", "II", "Pausa")
	pause_button.pressed.connect(pause_requested.emit)
	var speed_button := _button("SpeedButton", "", "Velocidade da caçada")
	speed_button.pressed.connect(func() -> void:
		HuntSpeed.toggle()
		_show_speed(speed_button)
	)
	_show_speed(speed_button)
	var below := HudParts.passive(HBoxContainer.new(), 6)
	root.add_child(below)
	_hearts.name = "Hearts"
	_hearts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hearts.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	below.add_child(_hearts)
	below.add_child(speed_button)
	below.add_child(pause_button)


static func _button(node_name: String, text: String, hint: String) -> Button:
	var button := PixelUI.make_button(text, BUTTON_SIZE)
	button.name = node_name
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 20)
	button.tooltip_text = hint
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	return button


static func _show_speed(button: Button) -> void:
	button.text = "2x" if HuntSpeed.is_double() else "1x"
	button.modulate = PixelUI.GOLD if HuntSpeed.is_double() else Color.WHITE


## The chances left in this stage, one heart each.
func show_hearts(left: int) -> void:
	PixelUI.clear(_hearts)
	for i in left:
		_hearts.add_child(PixelIcon.new("heart", HEART_SIZE))


func _connect_stage_charge() -> void:
	var charge := get_tree().get_first_node_in_group(Groups.STAGE_CHARGE)
	if charge == null:
		return
	charge.charge_updated.connect(_charge_bar.show_charge)
	_charge_bar.show_charge(charge.charge, charge.charge_target(), charge.charges_used)
	charge.spell_book_ready.connect(_player_panel.show_spells)
	if charge.spell_book != null:
		_player_panel.show_spells(charge.spell_book)
