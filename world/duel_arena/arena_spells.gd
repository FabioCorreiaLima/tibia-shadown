class_name ArenaSpells
extends RefCounted
## The picture, the look and the sounds of what is cast in the arena. The rules
## (damage, reach, recharge) are the server's; the art is the one of the hunts.

const ATTACK := "attack"
const RESOURCE := "res://abilities/spells/%s/%s.tres"
## The basic attack of each vocation borrows the look of one of its spells.
const ATTACKS := {
	"knight": {"icon": "weapon_mastery", "sound": "sword_swing", "impact": "sword_hit",
		"look": {"cls": "knight", "hit": "fx/steel_impact"}},
	"paladin": {"icon": "hunter_instinct", "sound": "bow_release", "impact": "arrow_hit",
		"look": {"cls": "paladin", "projectile": "arrow", "hit": "spear_hit"}},
	"sorcerer": {"icon": "quick_cast", "sound": "cast_fire", "impact": "impact_fire",
		"look": {"cls": "sorcerer", "projectile": "fx/fireball", "hit": "fx/fire_burst"}},
	"druid": {"icon": "mana_affinity", "sound": "cast_ice", "impact": "impact_ice",
		"look": {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter"}},
}


## {title, icon, look, sound, impact} of a spell of a vocation.
static func art(vocation: String, key: String) -> Dictionary:
	if key == ATTACK:
		var attack: Dictionary = ATTACKS.get(vocation, ATTACKS["knight"])
		return {"title": "Atacar", "icon": load("res://abilities/icons/talents/%s.png" % attack["icon"]),
			"look": attack["look"], "sound": attack["sound"], "impact": attack["impact"]}
	var spell: SpellData
	for folder: String in [vocation, "shared"]:
		var path := RESOURCE % [folder, key.replace(" ", "_")]
		if ResourceLoader.exists(path):
			spell = load(path)
	if spell == null:
		return art(vocation, ATTACK)
	return {"title": spell.display_name, "icon": spell.icon, "look": SpellLooks.of(spell),
		"sound": CombatSfx.cast_sound(spell), "impact": CombatSfx.impact_sound(spell)}
