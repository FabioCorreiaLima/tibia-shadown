extends PlayerBase
class_name Player
## O jogador da caçada e da cidade. A vocação, o movimento, a animação e o ataque
## vêm da PlayerBase e dos componentes dela. Aqui fica só o que é desta cena: a
## classe escolhida, os bônus de talento e equipamento, o dano por contato e as
## melhorias da partida.

@export var arena_time_manager: ArenaTimeManager
@export var hurtbox_area: Area2D
@export var town_mode: bool = false

@onready var player_texture: PlayerTexture = %PlayerTexture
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
## The element and the name of the last monster that touched the character.
var _touch_element := -1
var _touched_by := ""


func _ready() -> void:
	super._ready()
	# Armor weakens the spells of bosses, but never cancels them.
	max_blocked_share = 0.5
	var player_class := ClassManager.current_class
	var vocation := player_class.vocation_data
	if vocation != null:
		apply_vocation(vocation)
	_apply_skin(player_class, vocation)
	health_component.max_health = player_class.max_health
	if vocation != null:
		health_component.max_health = vocation.health_at(PlayerInventory.player_level())
		base_movement_speed = vocation.movement_speed
	else:
		base_movement_speed = float(player_class.move_speed)
	_apply_equipment_bonuses()
	_apply_stage_bonuses()
	if ApiClient.is_gm():
		health_component.invulnerable = true
		base_damage_multiplier *= GM_DAMAGE
	health_component.current_health = health_component.max_health
	# A stage has no dash: the touch controls keep only the joystick there.
	mobile_controls.set_dash_button_visible(town_mode)

	health_bar.visible = !town_mode
	if not town_mode:
		_start_regeneration()

	hurtbox_area.body_entered.connect(on_body_entered)
	hurtbox_area.body_exited.connect(on_body_exited)
	damage_interval_timer.timeout.connect(on_damage_interval_timer_timeout)
	health_component.health_decreased.connect(on_health_decreased)
	health_component.hurt.connect(_on_hurt)
	health_component.healed.connect(_on_healed)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	_update_health_bar()
	GameEvents.emit_player_spawned(self)


func _apply_skin(player_class: PlayerClass, vocation: VocationData) -> void:
	if vocation != null and vocation.sprite_frames != null:
		player_texture.sprite_frames = vocation.sprite_frames
	elif player_class.sprite_frames_path.is_empty():
		player_texture.set_player_skin(
			player_class.texture_path,
			player_class.texture_region,
			player_class.walk_texture_path,
			player_class.attack_texture_path
		)
	else:
		player_texture.set_sprite_frames_resource(player_class.sprite_frames_path)
	wear_outfit()


## Shows the outfit (traje) the character wears.
func wear_outfit() -> void:
	Outfits.dress(player_texture, figure, ClassManager.current_class.id, ApiClient.outfits.catalog, ApiClient.outfits.worn)


# Dano por contato: a regra antiga, 1 de dano a cada meio segundo enquanto um
# monstro encosta, menos durante o dash. Sai na fase 4, quando o monstro bater pelo AttackComponent.
func check_deal_damage() -> void:
	if number_colliding_bodies == 0 or not damage_interval_timer.is_stopped():
		return
	damage_interval_timer.start()
	if not movement.dashing:
		take_monster_hit(CONTACT_DAMAGE, _touch_element, _touched_by)


## A monster's blow or touch, softened by what the gear protects from and by the armor.
func take_monster_hit(damage: float, element: int, attacker: String) -> void:
	var softened := DamageCalculator.soften(DamageCalculator.resist(damage, stats.resistance_to(element)), stats.defense)
	damage_taken.emit(attacker, element, apply_damage(softened, element))


func on_body_entered(body: Node2D) -> void:
	number_colliding_bodies += 1
	if body is EnemyBase:
		_touch_element = (body as EnemyBase).attack_element
		_touched_by = (body as EnemyBase).title()
	check_deal_damage()


func on_body_exited(_body: Node2D) -> void:
	if number_colliding_bodies == 0: return
	number_colliding_bodies -= 1


func on_damage_interval_timer_timeout() -> void:
	check_deal_damage()


func on_health_decreased() -> void:
	GameEvents.emit_player_damaged()
	animation.play_hurt()
	$HitRandomStreamPlayer.play_random()


func _on_hurt(amount: float, _element: int) -> void:
	FloatingText.show_text(get_tree(), global_position + NUMBER_PLACE, "-%d" % maxi(roundi(amount), 1), FloatingText.PLAYER_HURT_COLOR)


func _on_healed(amount: float) -> void:
	if roundi(amount) > 0:
		FloatingText.show_text(get_tree(), global_position + NUMBER_PLACE, "+%d" % roundi(amount), FloatingText.HEAL_COLOR)


func on_ability_upgrade_added(ability_upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if ability_upgrade.id == 'player_speed':
		# Cada melhoria soma 10% à velocidade, por cima de talentos e equipamento.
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


## Soma o que os talentos e os encantamentos de fase dão a este personagem.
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
	var bonus: Dictionary = PlayerInventory.combat_bonuses()
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_movement_speed = maxf(base_movement_speed + float(bonus.get("speed", 0.0)) * 0.5, 10.0)
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier = float(bonus.get("damage_multiplier", 1.0))
	resistances = PlayerInventory.resistances()
