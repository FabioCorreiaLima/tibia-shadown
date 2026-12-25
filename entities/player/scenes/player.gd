class_name Player
extends PlayerBase
## The player of the hunts and of the town. Movement, animation and attack come
## from PlayerBase and its components; here is only what belongs to this scene:
## the bonuses of talents and gear, the monsters' touch and the upgrades of the hunt.

@export var arena_time_manager: ArenaTimeManager
@export var hurtbox_area: Area2D
@export var town_mode: bool = false

@onready var player_texture: AnimatedSprite2D = %PlayerTexture
@onready var figure: Node2D = $Visuals/Figure
@onready var damage_interval_timer := $DamageIntervalTimer as Timer
@onready var health_component := $HealthComponent as HealthComponent
@onready var mobile_controls: MobileControls = $MobileControls

## How much harder a GM hits, so a whole stage can be tested without gear.
const GM_DAMAGE := 10.0
const CONTACT_DAMAGE := 1.0
const REGENERATION_SECONDS := 5.0
## Where the numbers of life lost and gained start, from the feet.
const NUMBER_PLACE := Vector2(0, -48)

var number_colliding_bodies: int = 0
## How hard, the element and the name of the last monster that touched the character.
var _touch_damage := CONTACT_DAMAGE
var _touch_element := -1
var _touched_by := ""


func _ready() -> void:
	vocation_data = ClassManager.current_vocation_data
	character_sprite = player_texture
	super._ready()
	# Armor weakens the spells of bosses, but never cancels them.
	max_blocked_share = 0.5
	wear_outfit()
	_set_strength()
	# A stage has no dash: the touch controls keep only the joystick there.
	mobile_controls.set_dash_button_visible(town_mode)
	health_bar.visible = not town_mode
	if not town_mode:
		_start_regeneration()
	_listen()
	_update_health_bar()
	GameEvents.emit_player_spawned(self)


## What the level, the gear, the talents and the enchantments make of the class.
func _set_strength() -> void:
	health_component.max_health = vocation_data.health_at(PlayerInventory.player_level())
	_apply_equipment_bonuses()
	_apply_stage_bonuses()
	if ApiClient.is_gm():
		health_component.invulnerable = true
		base_damage_multiplier *= GM_DAMAGE
	health_component.current_health = health_component.max_health


func _listen() -> void:
	hurtbox_area.body_entered.connect(on_body_entered)
	hurtbox_area.body_exited.connect(on_body_exited)
	damage_interval_timer.timeout.connect(on_damage_interval_timer_timeout)
	health_component.health_decreased.connect(on_health_decreased)
	health_component.hurt.connect(_on_hurt)
	health_component.healed.connect(_on_healed)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)


## Shows the outfit (traje) the character wears.
func wear_outfit() -> void:
	Outfits.dress(player_texture, figure, ClassManager.current_class.id, ApiClient.outfits.catalog, ApiClient.outfits.worn)


## A monster's touch: CONTACT_DAMAGE every half a second, except during a dash.
func check_deal_damage() -> void:
	if number_colliding_bodies == 0 or not damage_interval_timer.is_stopped():
		return
	damage_interval_timer.start()
	if not movement.dashing:
		take_monster_hit(_touch_damage, _touch_element, _touched_by)


## A monster's blow or touch, softened by what the gear protects from and by the armor.
func take_monster_hit(damage: float, element: int, attacker: String) -> void:
	var softened := DamageCalculator.soften(DamageCalculator.resist(damage, stats.resistance_to(element)), stats.defense)
	damage_taken.emit(attacker, element, apply_damage(softened, element))


func on_body_entered(body: Node2D) -> void:
	number_colliding_bodies += 1
	_touch_damage = CONTACT_DAMAGE
	if body is StageEnemy:
		_touch_damage *= (body as StageEnemy).rage.damage_multiplier()
	if body is EnemyBase:
		_touch_element = (body as EnemyBase).attack_element
		_touched_by = (body as EnemyBase).title()
	check_deal_damage()


func on_body_exited(_body: Node2D) -> void:
	number_colliding_bodies = maxi(number_colliding_bodies - 1, 0)


func on_damage_interval_timer_timeout() -> void:
	check_deal_damage()


func on_health_decreased() -> void:
	GameEvents.emit_player_damaged()
	animation.play_hurt()
	CombatSfx.play(self, "player_hurt", global_position)


func _on_hurt(amount: float, _element: int) -> void:
	FloatingText.show_text(get_tree(), global_position + NUMBER_PLACE, "-%d" % maxi(roundi(amount), 1), FloatingText.PLAYER_HURT_COLOR)


func _on_healed(amount: float) -> void:
	if roundi(amount) > 0:
		FloatingText.show_text(get_tree(), global_position + NUMBER_PLACE, "+%d" % roundi(amount), FloatingText.HEAL_COLOR)


func on_ability_upgrade_added(ability_upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if ability_upgrade.id == "player_speed":
		# Each one adds 10% of speed, over talents and gear.
		base_movement_multiplier = 1.0 + 0.1 * float(current_upgrades["player_speed"]["quantity"])


## Gives back life for the whole stage, the boss included: so much per second, from
## the Regeneração talent and the Bênção vital enchantment.
func _start_regeneration() -> void:
	var per_second := float(StageBonuses.current().get("health_regen", 0.0))
	if per_second <= 0.0:
		return
	var clock := Timer.new()
	clock.wait_time = REGENERATION_SECONDS
	clock.autostart = true
	clock.timeout.connect(func() -> void: health_component.heal(per_second * REGENERATION_SECONDS))
	add_child(clock)


## Adds what the talents and the stage enchantments give to this character.
func _apply_stage_bonuses() -> void:
	var bonus := StageBonuses.current()
	if bonus.is_empty():
		return
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier *= 1.0 + float(bonus.get("damage", 0.0))
	base_movement_speed *= 1.0 + float(bonus.get("move_speed", 0.0))


## Adds what the worn equipment gives (bag screen) to this character.
func _apply_equipment_bonuses() -> void:
	var bonus: Dictionary = PlayerInventory.gear.combat_bonuses()
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_movement_speed = maxf(base_movement_speed + float(bonus.get("speed", 0.0)) * 0.5, 10.0)
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier = float(bonus.get("damage_multiplier", 1.0))
	resistances = PlayerInventory.gear.resistances()
