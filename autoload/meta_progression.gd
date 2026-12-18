extends Node

func _ready():
	GameEvents.experience_vial_collected.connect(on_experience_collected)

func add_meta_upgrade(upgrade: MetaUpgrade):
	var current := SaveManager.get_meta_upgrades()
	if not current.has(upgrade.id):
		current[upgrade.id] = {
			'quantity': 0
		}

	current[upgrade.id]['quantity'] += 1
	SaveManager.set_meta_upgrade(upgrade.id, current[upgrade.id])
	SaveManager.save()

func get_upgrade_count(upgrade_id: String) -> int:
	var current := SaveManager.get_meta_upgrades()
	if not current.has(upgrade_id): return 0
	return current[upgrade_id]['quantity']

func on_experience_collected(number: float) -> void:
	# With an account the server pays gold for each monster when the run ends.
	if ApiClient.has_active_player():
		return
	var current_currency := SaveManager.get_meta_upgrade_currency()
	SaveManager.set_meta_upgrade_currency(current_currency + number)
