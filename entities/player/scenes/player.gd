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
@onready var damage_interval_timer = $DamageIntervalTimer as Timer
@onready var health_component = $HealthComponent as HealthComponent
@onready var abilities = $Abilities
@onready var mobile_controls: MobileControls = $MobileControls

## How much harder a GM hits, so a whole stage can be tested without gear.
const GM_DAMAGE := 10.0

var number_colliding_bodies: int = 0


func _ready() -> void:
	super._ready()
	var player_class := ClassManager.current_class
	var vocation := player_class.vocation_data
	if vocation != null:
		apply_vocation(vocation)
	_apply_skin(player_class, vocation)
	health_component.max_health = player_class.max_health
	if vocation != null:
		health_component.max_health = vocation.max_health
		base_movement_speed = vocation.movement_speed
	else:
		base_movement_speed = float(player_class.move_speed)
	_apply_equipment_bonuses()
	_apply_talent_bonuses()
	if ApiClient.is_gm():
		health_component.invulnerable = true
		base_damage_multiplier *= GM_DAMAGE
	health_component.current_health = health_component.max_health
	# The stage HUD has its own pause button, and a stage has no dash: the
	# touch controls keep only the joystick there.
	mobile_controls.set_pause_button_visible(false)
	mobile_controls.set_dash_button_visible(town_mode)

	health_bar.visible = !town_mode
	if not town_mode:
		arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)

	hurtbox_area.body_entered.connect(on_body_entered)
	hurtbox_area.body_exited.connect(on_body_exited)
	damage_interval_timer.timeout.connect(on_damage_interval_timer_timeout)
	health_component.health_decreased.connect(on_health_decreased)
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
	# The outfit (traje) the character wears only changes the colors.
	Outfits.apply(player_texture, ApiClient.outfit_catalog, ApiClient.worn_outfit)


# Dano por contato: a regra antiga, 1 de dano a cada meio segundo enquanto um
# monstro encosta. Sai na fase 4, quando o monstro bater pelo AttackComponent.
func check_deal_damage() -> void:
	if number_colliding_bodies == 0 || !damage_interval_timer.is_stopped(): return

	health_component.damage(1)
	damage_interval_timer.start()


func on_body_entered(_body: Node2D) -> void:
	# Durante o dash o jogador não leva dano de contato.
	if movement.dashing:
		return

	number_colliding_bodies += 1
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


func on_ability_upgrade_added(ability_upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if ability_upgrade is Ability:
		var ability = ability_upgrade as Ability
		abilities.add_child(ability.ability_controller_scene.instantiate())
	elif ability_upgrade.id == 'player_speed':
		# Cada melhoria soma 10% à velocidade, por cima de talentos e equipamento.
		base_movement_multiplier = 1.0 + 0.1 * float(current_upgrades["player_speed"]["quantity"])


## The arena clock ticks every ArenaTimeManager.DIFFICULTY_INTERVAL seconds;
## the Regeneração talent gives back life on each tick (its bonus is life per second).
func on_arena_difficulty_increased(_difficulty: int):
	var per_second := float(TalentTree.current_bonuses().get("health_regen", 0.0))
	if per_second > 0.0:
		health_component.heal(per_second * float(ArenaTimeManager.DIFFICULTY_INTERVAL))


## Soma o que os talentos dão a este personagem.
func _apply_talent_bonuses() -> void:
	var bonus := TalentTree.current_bonuses()
	if bonus.is_empty():
		return
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier *= 1.0 + float(bonus.get("damage", 0.0))
	base_movement_speed *= 1.0 + float(bonus.get("move_speed", 0.0))


## Adds what the worn equipment gives (bag screen) to this character.
func _apply_equipment_bonuses() -> void:
	var inventory := get_node_or_null("/root/PlayerInventory")
	if inventory == null:
		return
	var bonus: Dictionary = inventory.combat_bonuses()
	health_component.max_health += float(bonus.get("max_health", 0.0))
	base_movement_speed = maxf(base_movement_speed + float(bonus.get("speed", 0.0)) * 0.5, 10.0)
	base_defense += float(bonus.get("defense", 0.0))
	base_damage_multiplier = float(bonus.get("damage_multiplier", 1.0))
