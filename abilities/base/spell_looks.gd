class_name SpellLooks
extends RefCounted
## Which pixel-art effect each spell shows (SpellVisuals plays them). Sheets
## are one row of square frames, in two places:
##   abilities/spells/<class>/effects/<name>.png  tools/sprites/spell_fx/build.py
##                                             tools/sprites/build_painted_spells.py
##   effects/sprites/spells/<name>.png            written "fx/<name>" in a look;
##                                                tools/sprites/build_effect_sheets.py
## A spell without a line in LOOKS (the bosses') gets its element's look.
##
## Keys a look can have:
##   projectile: looping sheet that flies to the target (drawn pointing right)
##   path:       how the projectile gets there: "weave" from side to side,
##               "lob" through the air; straight without it
##   size:       how much bigger the projectile or the pieces are drawn
##   spin, tail: the projectile turns on itself; leaves fading copies behind
##   hit:        played where a projectile or a strike lands ("hit_size": bigger)
##   strike:     played on the target of a single-target spell
##   pattern:    how an area's "piece" moves (see SpellPatterns); instead of ring
##   base:       a sheet as big as the area, on the ground, below everyone and the pattern
##   orbit:      looping sheet that turns around the caster while a field lasts
##               (SpellOrbit); "outward" points it away from the caster
##   under:      a "blast" lies on the ground, under whoever is there
##   ring:       small sheet repeated around the caster at the spell's radius
##   turn:       ring pieces face along the circle (sword swings)
##   center:     played once on the caster's spot
##   aura:       played on the caster and follows them
##   plus:       a few of these rise from the caster (healing)
##   shield:     a bubble around the caster while the spell lasts:
##               fx/<name>_raise, _bubble (loop), _break
##   status:     marks around the caster while the spell lasts:
##               fx/<name>_start, _loop (loop), _end
##   flash:      the burst where a projectile leaves, turned to its side
##   ground:     what an area leaves on the ground for a moment
##   mark:       a status (same three sheets) on whoever the spell hurts;
##               it only shows the element, the rules don't change
##   link:       stretched between one enemy and the next of a chain
##   fuse:       turns on the ground while a grenade waits
## The last five come from TOUCHES, by element, unless the look has its own.

const LOOKS := {
	# Knight: steel, blood and guard.
	"exori hur": {"cls": "knight", "projectile": "flying_sword", "hit": "fx/steel_impact"},
	"exori": {"cls": "knight", "pattern": "blast", "piece": "spin_slash"},
	"exori amp kor": {"cls": "knight", "strike": "cross_cut", "link": "fx/chain_arc"},
	"exori ico": {"cls": "knight", "projectile": "fx/steel_charged", "size": 1.5, "tail": true, "hit": "cross_cut"},
	"exori mas": {"cls": "knight", "pattern": "blast", "piece": "ground_break", "under": true, "mark": "stun"},
	"exori min": {"cls": "knight", "pattern": "blast", "piece": "blade_storm"},
	"exeta res": {"cls": "knight", "pattern": "blast", "piece": "war_cry", "under": true},
	"laminas em volta": {"cls": "knight", "orbit": "flying_sword"},
	"furacao de aco": {"cls": "knight", "pattern": "whirl", "piece": "flying_sword", "base": "blade_storm"},
	"terra partida": {"cls": "knight", "pattern": "rain", "piece": "ground_break", "size": 0.6, "base": "ground_break", "ground": "rock", "mark": "stun"},
	"exura ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"exura med ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"utamo tempo": {"cls": "knight", "shield": "holy"},
	"utito tempo": {"cls": "knight", "status": "strength_up"},
	# Paladin: the archer, holy light.
	"exori san": {"cls": "paladin", "projectile": "guiding_star", "hit": "fx/holy_hit"},
	"exevo mas san": {"cls": "paladin", "pattern": "rain", "piece": "holy_beam"},
	"exevo tempo mas san": {"cls": "paladin", "pattern": "burst", "piece": "guiding_star", "size": 0.8, "center": "holy_blast"},
	"exori con": {"cls": "paladin", "projectile": "heavy_arrow", "hit": "arrow_break"},
	"exori mas san": {"cls": "paladin", "pattern": "blast", "piece": "holy_blast"},
	"exori min paladin": {"cls": "paladin", "pattern": "blast", "piece": "arrow_rain"},
	"circulo de flechas": {"cls": "paladin", "orbit": "heavy_arrow"},
	"chuva de flechas": {"cls": "paladin", "pattern": "rain", "piece": "arrow_rain", "size": 0.8},
	"juizo de luz": {"cls": "paladin", "pattern": "rain", "piece": "holy_beam", "size": 1.5, "base": "holy_blast"},
	"exura san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"exura gran san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"utori con": {"cls": "paladin", "status": "strength_up"},
	"utori hur": {"cls": "paladin", "status": "haste"},
	# Sorcerer: fire, energy and death.
	"exori vis": {"cls": "sorcerer", "projectile": "fx/spark_orb", "size": 1.4, "hit": "fx/lightning_strike"},
	"exevo gran mas flam": {"cls": "sorcerer", "pattern": "blast", "piece": "fx/fire_explosion"},
	"exevo gran mas vis": {"cls": "sorcerer", "pattern": "rain", "piece": "fx/lightning_strike", "center": "storm_burst"},
	"exevo vis lux": {"cls": "sorcerer", "pattern": "swell", "piece": "fx/storm_ring"},
	"exori flam": {"cls": "sorcerer", "projectile": "fx/fireball", "size": 1.6, "tail": true, "hit": "fx/fire_explosion"},
	"exori mort": {"cls": "sorcerer", "projectile": "dark_skull", "path": "weave", "hit": "soul_burst"},
	"punhos de forca": {"cls": "sorcerer", "orbit": "force_fist", "outward": true},
	"tempestade sombria": {"cls": "sorcerer", "pattern": "rays", "piece": "fx/lightning_strike", "base": "storm_burst"},
	"colheita de almas": {"cls": "sorcerer", "pattern": "whirl", "piece": "dark_skull", "base": "shadow_vortex"},
	"exura vita": {"cls": "sorcerer", "status": "heal", "plus": "heal_plus"},
	"utamo vita": {"cls": "sorcerer", "shield": "arcane"},
	# Druid: ice, earth and nature.
	"exori frigo": {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter"},
	"exevo frigo hur": {"cls": "druid", "pattern": "rays", "piece": "fx/ice_spikes", "size": 1.4, "center": "fx/frost_nova"},
	"exevo gran mas frigo": {"cls": "druid", "pattern": "rain", "piece": "fx/ice_spikes_large", "center": "fx/ice_burst", "ground": "fx/snow_swirl"},
	"exevo ulus tera": {"cls": "druid", "pattern": "spiral", "piece": "vine", "size": 1.6, "center": "fx/poison_cloud"},
	"exevo gran frigo hur": {"cls": "druid", "projectile": "fx/plasma_charged", "hit": "fx/ice_burst"},
	"exori moe ico": {"cls": "druid", "projectile": "fx/frost_crystal", "size": 1.3, "path": "lob", "hit": "fx/ice_spikes_large", "flash": "fx/plasma_muzzle_flash", "mark": "freeze"},
	"exori tera": {"cls": "druid", "projectile": "thorn_ball", "path": "lob", "hit": "fx/nature_hit"},
	"espinhos do chao": {"cls": "druid", "orbit": "thorn_ball", "ground": "vine"},
	"era do gelo": {"cls": "druid", "pattern": "spiral", "piece": "fx/ice_spikes_large", "base": "fx/frost_nova", "ground": "fx/snow_swirl"},
	"furia da mata": {"cls": "druid", "pattern": "whirl", "piece": "thorn_ball", "size": 1.2, "base": "fx/poison_cloud", "ground": "vine"},
	"exura gran mas res": {"cls": "druid", "ring": "heal_plus", "status": "heal"},
	"exura sio": {"cls": "druid", "status": "heal", "plus": "heal_plus"},
	"utito dru": {"cls": "druid", "shield": "nature"},
	"utura sio": {"cls": "druid", "status": "heal", "plus": "heal_plus"},
}

## Spells with no line above, by element (SpellData.Element).
const ELEMENT_LOOKS := {
	SpellData.Element.PHYSICAL: {"cls": "knight", "projectile": "fx/steel_projectile", "hit": "fx/steel_impact", "strike": "cross_cut", "ring": "rock", "center": "fx/steel_blast", "shield": "holy"},
	SpellData.Element.FIRE: {"cls": "sorcerer", "projectile": "fx/fireball", "hit": "fx/fire_burst", "strike": "fx/flame_pillar_large", "ring": "fx/flame_pillar", "center": "fx/fire_explosion", "shield": "holy"},
	SpellData.Element.ENERGY: {"cls": "sorcerer", "projectile": "fx/spark_orb", "hit": "fx/thunder_burst", "strike": "fx/lightning_strike", "ring": "fx/crackle", "center": "fx/storm_ring", "shield": "arcane"},
	SpellData.Element.ICE: {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter", "strike": "fx/ice_spikes_large", "ring": "fx/ice_spikes", "center": "fx/frost_nova", "shield": "frost"},
	SpellData.Element.EARTH: {"cls": "druid", "projectile": "earth_glob", "hit": "fx/acid_splash", "strike": "fx/acid_puddle", "ring": "fx/acid_splash", "center": "fx/poison_cloud", "shield": "nature"},
	SpellData.Element.HOLY: {"cls": "paladin", "projectile": "holy_star", "hit": "fx/holy_hit", "strike": "holy_beam", "ring": "holy_star", "center": "fx/holy_break", "shield": "holy"},
	SpellData.Element.DEATH: {"cls": "sorcerer", "projectile": "fx/arcane_charged", "hit": "fx/void_blast", "strike": "fx/void_collapse", "ring": "fx/void_impact", "center": "shadow_vortex", "shield": "arcane"},
}

## Small touches every harmful spell of an element gets.
const TOUCHES := {
	SpellData.Element.PHYSICAL: {"flash": "fx/steel_muzzle_flash"},
	SpellData.Element.FIRE: {"ground": "fx/burning_ground", "mark": "burn"},
	SpellData.Element.ENERGY: {"flash": "fx/arcane_muzzle_flash", "ground": "fx/spark_fountain", "mark": "stun", "link": "fx/chain_arc"},
	SpellData.Element.ICE: {"flash": "fx/plasma_muzzle_flash", "ground": "fx/frost_crystal", "mark": "freeze"},
	SpellData.Element.EARTH: {"ground": "fx/acid_drip", "mark": "poison"},
	SpellData.Element.HOLY: {"fuse": "ember_rune_circle"},
	SpellData.Element.DEATH: {"flash": "fx/void_muzzle_flash", "mark": "weaken"},
}

## Sheets with a second one that finishes them.
const ENDINGS := {
	"fx/flame_pillar": "fx/flame_pillar_fade", "fx/frost_nova": "fx/frost_nova_fade",
	"fx/storm_ring": "fx/storm_ring_fade", "fx/rune_ring": "fx/rune_ring_fade",
}


static func of(spell: SpellData) -> Dictionary:
	if spell == null:
		return {}
	var look := _own_look(spell)
	if spell.damage <= 0.0 or look.is_empty():
		return look
	var full: Dictionary = TOUCHES.get(spell.element, {}).duplicate()
	full.merge(look, true)
	return full


static func _own_look(spell: SpellData) -> Dictionary:
	if LOOKS.has(spell.spell_name):
		return LOOKS[spell.spell_name]
	var look: Dictionary = ELEMENT_LOOKS.get(spell.element, {})
	if spell.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE]:
		return {"cls": look["cls"], "status": "heal"} if spell.heal_amount > 0.0 else {"cls": look["cls"], "shield": look["shield"]}
	# Only a spell on the caster itself puts a shield up.
	look = look.duplicate()
	look.erase("shield")
	return look
