extends Control

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const BLUE := Color("#70B9D2")

@onready var player1_label: Label = $Player1Label
@onready var player2_label: Label = $Player2Label
@onready var health_bar1: ProgressBar = $HealthBar1
@onready var health_bar2: ProgressBar = $HealthBar2
@onready var mana_bar1: ProgressBar = $ManaBar1
@onready var mana_bar2: ProgressBar = $ManaBar2

var player1_name: String = "Jogador 1"
var player2_name: String = "Jogador 2"
var is_ready: bool = false

func _ready() -> void:
	_UpdateLabels()

func _UpdateLabels() -> void:
	player1_label.text = "%s: %d/%d" % [player1_name, health_bar1.value, health_bar1.max_value]
	player2_label.text = "%s: %d/%d" % [player2_name, health_bar2.value, health_bar2.max_value]

func SetPlayer1Name(name: String) -> void:
	player1_name = name
	_UpdateLabels()

func SetPlayer2Name(name: String) -> void:
	player2_name = name
	_UpdateLabels()

func SetHealth(player: int, current: float, max: float) -> void:
	if player == 1:
		health_bar1.value = current
		health_bar1.max_value = max
	elif player == 2:
		health_bar2.value = current
		health_bar2.max_value = max
	_UpdateLabels()

func SetMana(player: int, current: float, max: float) -> void:
	if player == 1:
		mana_bar1.value = current
		mana_bar1.max_value = max
	elif player == 2:
		mana_bar2.value = current
		mana_bar2.max_value = max
	_UpdateLabels()

func SetReady() -> void:
	is_ready = true
