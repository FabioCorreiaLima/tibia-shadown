extends CanvasLayer

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const RED := Color("#B85354")
const BLUE := Color("#70B9D2")
const GOLD := Color("#F5C64E")
const GREEN := Color("#6FAE72")

@export var health_bar: ProgressBar
@export var mana_bar: ProgressBar
@export var xp_bar: ProgressBar
@export var time_label: Label
@export var pause_button: Button

var _player: Node2D
var _health_component: HealthComponent
var _entity_base: EntityBase
var _experience_manager: ExperienceManager
var _arena_time_manager: ArenaTimeManager

func _ready() -> void:
	# Barra de vida do player (grupo 'player')
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null:
		_health_component = _player.get_node_or_null("HealthComponent") as HealthComponent
		_entity_base = _player as EntityBase
		if _health_component != null:
			_health_component.health_changed.connect(_on_health_changed)
			_health_component.died.connect(_on_player_died)
			_refresh_health()
		if _entity_base != null:
			_refresh_mana()

	# Barra de XP via ExperienceManager (autoload de cena ou busca na árvore)
	_experience_manager = get_tree().get_first_node_in_group("experience_manager") as ExperienceManager
	if _experience_manager == null:
		_experience_manager = get_node_or_null("/root/ExperienceManager") as ExperienceManager
	if _experience_manager != null:
		_experience_manager.experience_updated.connect(_on_xp_updated)
		_refresh_xp()
	else:
		if xp_bar != null:
			xp_bar.visible = false

	# Tempo da arena
	_arena_time_manager = get_tree().get_first_node_in_group("arena_time_manager") as ArenaTimeManager
	if _arena_time_manager == null:
		_arena_time_manager = get_node_or_null("/root/ArenaTimeManager") as ArenaTimeManager
	if _arena_time_manager != null:
		_refresh_time()

	# Botão pausa
	if pause_button != null:
		pause_button.pressed.connect(_on_pause_pressed)

	# Referências diretas do inspector (fallback)
	if health_bar == null and _health_component != null:
		health_bar = _player.get_node_or_null("HealthBar") as ProgressBar
	if mana_bar == null and _entity_base != null:
		mana_bar = _player.get_node_or_null("ManaBar") as ProgressBar

func _process(delta: float) -> void:
	if _arena_time_manager != null and time_label != null:
		var elapsed := _arena_time_manager.get_time_elapsed()
		time_label.text = format_seconds_to_string(elapsed)

func _refresh_health() -> void:
	if _health_component == null: return
	if health_bar != null:
		health_bar.max_value = _health_component.max_health
		health_bar.value = _health_component.current_health

func _refresh_mana() -> void:
	if _entity_base == null: return
	if mana_bar != null:
		mana_bar.max_value = _entity_base.base_max_mana
		mana_bar.value = _entity_base.current_mana

func _refresh_xp() -> void:
	if _experience_manager == null: return
	if xp_bar != null:
		xp_bar.max_value = _experience_manager.target_experience
		xp_bar.value = _experience_manager.current_experience

func _refresh_time() -> void:
	if time_label != null and _arena_time_manager != null:
		time_label.text = format_seconds_to_string(_arena_time_manager.get_time_elapsed())

func _on_health_changed() -> void:
	_refresh_health()

func _on_player_died() -> void:
	if time_label != null:
		time_label.text = "00:00"

func _on_xp_updated(current: float, target: float) -> void:
	_refresh_xp()

func _on_pause_pressed() -> void:
	var pause_scene = preload("res://scenes/ui/pause_menu.tscn")
	add_child(pause_scene.instantiate())
