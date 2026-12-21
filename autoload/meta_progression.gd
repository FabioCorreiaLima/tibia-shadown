extends Node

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
