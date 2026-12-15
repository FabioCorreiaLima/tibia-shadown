extends Node

@export var experience_manager: ExperienceManager
@export var upgrade_screen_scene: PackedScene

var current_upgrades = {}
var upgrade_pool: WeightedTable = WeightedTable.new()

var upgrade_anvil = preload('res://abilities/upgrades/anvil.tres')
var upgrade_axe = preload('res://abilities/upgrades/axe.tres')
var upgrade_axe_damage = preload('res://abilities/upgrades/axe_damage.tres')
var upgrade_player_speed = preload('res://abilities/upgrades/player_speed.tres')

const CHOICES := 3
## The stage bar fills from the experience the monsters drop. Each time it
## is full the spell choice opens, up to MAX_CHARGES times in one stage.
const MAX_CHARGES := 38
const FIRST_CHARGE := 2
const CHARGE_GROWTH_EVERY := 5

signal charge_updated(current: float, target: float, charges: int, max_charges: int)

var charge := 0.0
var charges_used := 0
const SpellBarScript = preload("res://ui/scenes/stage_spell_bar.gd")

var spell_book: StageSpellBook

func _ready():
	upgrade_pool.add_item(upgrade_axe, 10)
	upgrade_pool.add_item(upgrade_anvil, 10)
	upgrade_pool.add_item(upgrade_player_speed, 5)
	
	add_to_group("stage_charge")
	GameEvents.experience_vial_collected.connect(_on_experience_collected)
	_setup_spell_book.call_deferred()


func charge_target() -> float:
	return float(FIRST_CHARGE + charges_used / CHARGE_GROWTH_EVERY)


func _on_experience_collected(amount: float) -> void:
	if charges_used >= MAX_CHARGES:
		return
	charge += amount
	if charge >= charge_target():
		charge = 0.0
		charges_used += 1
		charge_updated.emit(charge, charge_target(), charges_used, MAX_CHARGES)
		open_choice()
	else:
		charge_updated.emit(charge, charge_target(), charges_used, MAX_CHARGES)


func _setup_spell_book() -> void:
	var scene := get_tree().current_scene
	var player := scene.find_child("Player", true, false) as Node2D if scene != null else null
	if player == null:
		return
	spell_book = StageSpellBook.new()
	spell_book.name = "StageSpellBook"
	add_child(spell_book)
	spell_book.setup(player)
	var bar := SpellBarScript.new()
	bar.name = "StageSpellBar"
	add_child(bar)
	bar.setup(spell_book)


func apply_upgrade(upgrade: AbilityUpgrade) -> void:
	var has_upgrade = current_upgrades.has(upgrade.id)
	if !has_upgrade:
		current_upgrades[upgrade.id] = {
			'resource': upgrade,
			'quantity': 1
		}
	else:
		current_upgrades[upgrade.id]['quantity'] += 1
	
	if upgrade.max_quantity > 0:
		var current_quantity = current_upgrades[upgrade.id]['quantity']
		if current_quantity == upgrade.max_quantity:
			upgrade_pool.remove_item(upgrade)
	
	update_upgrade_pool(upgrade)
	GameEvents.emit_ability_upgrade_added(upgrade, current_upgrades)

func update_upgrade_pool(chosen_upgrade: AbilityUpgrade) -> void:
	if chosen_upgrade.id == upgrade_axe.id:
		upgrade_pool.add_item(upgrade_axe_damage, 10)
	
	
## Three choices per level: up to two spells (new ones or a higher rank of
## one already learned) and one of the other upgrades.
func pick_upgrades() -> Array[AbilityUpgrade]:
	var chosen_upgrades: Array[AbilityUpgrade] = []
	var spells: Array[SpellUpgrade] = []
	if spell_book != null:
		spells = spell_book.spell_offers()
	spells.shuffle()
	for offer in spells:
		if chosen_upgrades.size() >= 2:
			break
		chosen_upgrades.append(offer)
	var generic: Array[AbilityUpgrade] = []
	for i in CHOICES:
		if upgrade_pool.items.size() == generic.size():
			break
		generic.append(upgrade_pool.pick_item(generic))
	for g in generic:
		if chosen_upgrades.size() >= CHOICES:
			break
		chosen_upgrades.append(g)
	for offer in spells:
		if chosen_upgrades.size() >= CHOICES:
			break
		if not chosen_upgrades.has(offer):
			chosen_upgrades.append(offer)
	return chosen_upgrades


func on_upgrade_selected(upgrade: AbilityUpgrade) -> void:
	if upgrade is SpellUpgrade:
		spell_book.apply_upgrade(upgrade as SpellUpgrade)
		return
	apply_upgrade(upgrade)


func open_choice() -> void:
	var upgrade_screen_instance = upgrade_screen_scene.instantiate()
	var chosen_upgrades = pick_upgrades()
	if chosen_upgrades.is_empty():
		upgrade_screen_instance.free()
		return
	add_child(upgrade_screen_instance)
	upgrade_screen_instance.set_ability_upgrades(chosen_upgrades as Array[AbilityUpgrade])
	upgrade_screen_instance.upgrade_selected.connect(on_upgrade_selected)
