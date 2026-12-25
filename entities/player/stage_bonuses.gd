class_name StageBonuses
extends RefCounted
## What helps the character in a stage besides the worn items: the talents and
## the stage part of the running enchantments, summed by the names of the
## talents' bonuses (move_speed, health_regen, cooldown, spell_area...).


static func current() -> Dictionary:
	var total := TalentTree.current_bonuses()
	var enchanted: Dictionary = ApiClient.enchantments.bonuses()["stage"]
	for bonus: String in enchanted:
		total[bonus] = float(total.get(bonus, 0.0)) + float(enchanted[bonus])
	return total
