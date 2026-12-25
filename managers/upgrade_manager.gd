extends Node

@export var experience_manager: ExperienceManager
@export var upgrade_screen_scene: PackedScene

const CHOICES := 3
## The stage bar fills from the experience the monsters drop. Each time it
## is full the spell choice opens, up to MAX_CHARGES times in one stage.
const MAX_CHARGES := 38
const FIRST_CHARGE := 4
## The next choices ask for this much more, a step up every CHARGE_GROWTH_EVERY.
const CHARGE_GROWTH := 2
const CHARGE_GROWTH_EVERY := 5
## How many times per stage the choice can be drawn again.
const REROLLS_PER_STAGE := 4

signal charge_updated(current: float, target: float, charges: int)
## The stage HUD listens for this to show the spells at the top.
signal spell_book_ready(book: StageSpellBook)

var charge := 0.0
var charges_used := 0
var rerolls_left := REROLLS_PER_STAGE

var spell_book: StageSpellBook

func _ready() -> void:
	add_to_group(Groups.STAGE_CHARGE)
	GameEvents.experience_vial_collected.connect(_on_experience_collected)
	_setup_spell_book.call_deferred()


func charge_target() -> float:
	return float(FIRST_CHARGE + CHARGE_GROWTH * (charges_used / CHARGE_GROWTH_EVERY))


func _on_experience_collected(amount: float) -> void:
	if charges_used >= MAX_CHARGES:
		return
	charge += amount
	if charge >= charge_target():
		charge = 0.0
		charges_used += 1
		charge_updated.emit(charge, charge_target(), charges_used)
		open_choice()
	else:
		charge_updated.emit(charge, charge_target(), charges_used)


func _setup_spell_book() -> void:
	var scene := get_tree().current_scene
	var player := scene.find_child("Player", true, false) as EntityBase if scene != null else null
	if player == null:
		return
	spell_book = StageSpellBook.new()
	spell_book.name = "StageSpellBook"
	add_child(spell_book)
	spell_book.setup(player)
	spell_book_ready.emit(spell_book)


## Three choices per level, all of them spells of the lists (tools/content/data):
## a supreme one, new ones or the next star of one already learned. Fewer when
## that is all there is left, and none when every spell has every star.
func pick_upgrades() -> Array[AbilityUpgrade]:
	var chosen_upgrades: Array[AbilityUpgrade] = []
	if spell_book == null:
		return chosen_upgrades
	var spells := spell_book.spell_offers()
	spells.shuffle()
	# A supreme spell doesn't depend on luck: once ready it is on the first card.
	chosen_upgrades.assign((spell_book.supreme_offers() + spells).slice(0, CHOICES))
	return chosen_upgrades


func open_choice() -> void:
	var chosen_upgrades := pick_upgrades()
	if chosen_upgrades.is_empty():
		return
	var upgrade_screen_instance := upgrade_screen_scene.instantiate()
	add_child(upgrade_screen_instance)
	upgrade_screen_instance.set_spell_slots(spell_book)
	upgrade_screen_instance.set_ability_upgrades(chosen_upgrades)
	upgrade_screen_instance.set_reroll(rerolls_left, reroll_choice.bind(upgrade_screen_instance))
	upgrade_screen_instance.upgrade_selected.connect(spell_book.apply_upgrade)


## "Draw again" on the choice: three new cards, while draws are left.
func reroll_choice(screen: Node) -> void:
	if rerolls_left <= 0 or not is_instance_valid(screen):
		return
	rerolls_left -= 1
	screen.set_ability_upgrades(pick_upgrades())
	screen.set_reroll(rerolls_left, reroll_choice.bind(screen))
