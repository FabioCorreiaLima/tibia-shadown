extends CanvasLayer
## Top of the screen in a stage, in the spirit of mobile hunting games:
##  [portrait] [life bar        ] [  timer  ]
##             [atk  def  speed ] [gold kills]
##             [spells + recharge][gems      ]
##  [ wide spell charge bar             level ]
##                              [ eye ][ pause ]
## The eye hides everything above it.
## Each part is in ui/scripts/game_hud/; here they are put together and
## connected to the stage.

## The stage listens and opens its pause menu.
signal pause_requested

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var pause_button: Button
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
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(safe)
	var root := HudParts.passive(VBoxContainer.new(), 6)
	root.name = "HudRoot"
	safe.add_child(root)
	var top := HudParts.passive(HBoxContainer.new(), 6)
	root.add_child(top)
	top.add_child(_player_panel)
	top.add_child(_stage_panel)
	root.add_child(_charge_bar)

	pause_button = PixelUI.make_button("II", Vector2(50, 46))
	pause_button.name = "PauseButton"
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.tooltip_text = "Pausa"
	pause_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause_button.custom_minimum_size = Vector2(50, 46)
	pause_button.pressed.connect(pause_requested.emit)
	var buttons := HudParts.passive(HBoxContainer.new(), 6)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_child(HudToggle.new([top, _charge_bar]))
	buttons.add_child(pause_button)
	root.add_child(buttons)


func _connect_stage_charge() -> void:
	var charge := get_tree().get_first_node_in_group(Groups.STAGE_CHARGE)
	if charge == null:
		return
	charge.charge_updated.connect(_charge_bar.show_charge)
	_charge_bar.show_charge(charge.charge, charge.charge_target(), charge.charges_used, charge.MAX_CHARGES)
	charge.spell_book_ready.connect(_player_panel.show_spells)
	if charge.spell_book != null:
		_player_panel.show_spells(charge.spell_book)
