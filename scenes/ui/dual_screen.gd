extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var player1_label: Label
var player2_label: Label
var health_bar1: ProgressBar
var health_bar2: ProgressBar
var mana_bar1: ProgressBar
var mana_bar2: ProgressBar

var player1_name: String = "Jogador 1"
var player2_name: String = "Jogador 2"
var is_ready: bool = false


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Modo em Dupla",
		_on_back,
		Vector2(540.0, 560.0),
		"Co-op local no mesmo dispositivo"
	)
	var body: VBoxContainer = shell["body"]

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	var p1_card := _build_player_card(1)
	list.add_child(p1_card)

	var p2_card := _build_player_card(2)
	list.add_child(p2_card)

	var info := PixelUI.make_label(
		"Conecte ou configure dois controles no menu de modos para jogar em dupla.",
		13,
		PixelUI.MUTED_TEXT,
		true
	)
	list.add_child(info)

	_UpdateLabels()
	SetReady()


func _build_player_card(player_num: int) -> Control:
	var card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var title := PixelUI.make_label("", 16, PixelUI.INK, false)
	v.add_child(title)

	var hp_bar := ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0, 14)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.show_percentage = false
	PixelUI.style_progress_bar(hp_bar, PixelUI.GREEN)
	v.add_child(hp_bar)

	var mp_bar := ProgressBar.new()
	mp_bar.custom_minimum_size = Vector2(0, 12)
	mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_bar.max_value = 50.0
	mp_bar.value = 50.0
	mp_bar.show_percentage = false
	PixelUI.style_progress_bar(mp_bar, PixelUI.BLUE)
	v.add_child(mp_bar)

	if player_num == 1:
		player1_label = title
		health_bar1 = hp_bar
		mana_bar1 = mp_bar
	else:
		player2_label = title
		health_bar2 = hp_bar
		mana_bar2 = mp_bar

	return card


func _UpdateLabels() -> void:
	if player1_label != null and health_bar1 != null:
		player1_label.text = "%s: %d/%d HP" % [player1_name, int(health_bar1.value), int(health_bar1.max_value)]
	if player2_label != null and health_bar2 != null:
		player2_label.text = "%s: %d/%d HP" % [player2_name, int(health_bar2.value), int(health_bar2.max_value)]


func SetPlayer1Name(p_name: String) -> void:
	player1_name = p_name
	_UpdateLabels()


func SetPlayer2Name(p_name: String) -> void:
	player2_name = p_name
	_UpdateLabels()


func SetHealth(player: int, current: float, max_val: float) -> void:
	if player == 1 and health_bar1 != null:
		health_bar1.max_value = max_val
		health_bar1.value = current
	elif player == 2 and health_bar2 != null:
		health_bar2.max_value = max_val
		health_bar2.value = current
	_UpdateLabels()


func SetMana(player: int, current: float, max_val: float) -> void:
	if player == 1 and mana_bar1 != null:
		mana_bar1.max_value = max_val
		mana_bar1.value = current
	elif player == 2 and mana_bar2 != null:
		mana_bar2.max_value = max_val
		mana_bar2.value = current
	_UpdateLabels()


func SetReady() -> void:
	is_ready = true


func _on_back() -> void:
	back_pressed.emit()
