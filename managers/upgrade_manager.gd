extends Node

@export var experience_manager: ExperienceManager
@export var upgrade_screen_scene: PackedScene

var current_upgrades = {}

const CHOICES := 3
## The stage bar fills from the experience the monsters drop. Each time it
## is full the spell choice opens, up to MAX_CHARGES times in one stage.
const MAX_CHARGES := 38
const FIRST_CHARGE := 2
const CHARGE_GROWTH_EVERY := 5
## How many times per stage the choice can be drawn again.
const REROLLS_PER_STAGE := 4

signal charge_updated(current: float, target: float, charges: int, max_charges: int)
## The stage HUD listens for this to show the spells at the top.
signal spell_book_ready(book: StageSpellBook)

var charge := 0.0
var charges_used := 0
var rerolls_left := REROLLS_PER_STAGE

var spell_book: StageSpellBook

func _ready():
	add_to_group(Groups.STAGE_CHARGE)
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
	spell_book_ready.emit(spell_book)


func apply_upgrade(upgrade: AbilityUpgrade) -> void:
	var has_upgrade = current_upgrades.has(upgrade.id)
	if !has_upgrade:
		current_upgrades[upgrade.id] = {
			'resource': upgrade,
			'quantity': 1
		}
	else:
		current_upgrades[upgrade.id]['quantity'] += 1
	
	GameEvents.emit_ability_upgrade_added(upgrade, current_upgrades)


## Three choices per level, all spells of the list (tibia_spells_completo.zip):
## new ones, or the next star of one already learned. The old upgrades (axe,
## anvil, speed) and the heals and buffs are not offered in a stage.
func pick_upgrades() -> Array[AbilityUpgrade]:
	var chosen_upgrades: Array[AbilityUpgrade] = []
	var spells: Array[SpellUpgrade] = []
	if spell_book != null:
		spells = spell_book.spell_offers()
	spells.shuffle()
	for offer in spells:
		if chosen_upgrades.size() >= CHOICES:
			break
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
	if spell_book != null:
		upgrade_screen_instance.set_spell_slots(spell_book.learned_spells(), spell_book.slot_count())
	upgrade_screen_instance.set_ability_upgrades(chosen_upgrades as Array[AbilityUpgrade])
	upgrade_screen_instance.set_reroll(rerolls_left, reroll_choice.bind(upgrade_screen_instance))
	upgrade_screen_instance.upgrade_selected.connect(on_upgrade_selected)


## "Draw again" on the choice: three new cards, while draws are left.
func reroll_choice(screen: Node) -> void:
	if rerolls_left <= 0 or not is_instance_valid(screen):
		return
	rerolls_left -= 1
	screen.set_ability_upgrades(pick_upgrades())
	screen.set_reroll(rerolls_left, reroll_choice.bind(screen))
