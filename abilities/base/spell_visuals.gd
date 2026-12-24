extends RefCounted
class_name SpellVisuals
## Which pixel-art effect each spell shows, and helpers that play them. Sheets
## are one row of square frames, in two places:
##   abilities/spells/<class>/effects/<name>.png  tools/sprites/spell_fx/build.py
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

const SHARED_DIR := "res://effects/sprites/spells/"
const SHARED_PREFIX := "fx/"
## Healing is over at once; its marks stay this long.
const HEAL_SECONDS := 1.2
const MARK_SECONDS := 0.9
## What an area leaves on the ground: how many, and for how long.
const GROUND_PIECES := 5
const GROUND_SECONDS := 1.0
## The three sheets of an effect that lasts: how it comes, stays and goes.
const LASTING_PARTS := {"shield": ["raise", "bubble", "break"], "status": ["start", "loop", "end"]}
## Middle of a lasting effect above the feet of someone this tall.
const LASTING_CENTER_Y := {"shield": -16.0, "status": -24.0}
const LASTING_FIGURE_HEIGHT := 48.0

const LOOKS := {
	# Knight: steel, blood and guard.
	"exori hur": {"cls": "knight", "projectile": "orbit_blade", "size": 1.7, "spin": true, "hit": "fx/steel_impact"},
	"exori": {"cls": "knight", "pattern": "sweep", "piece": "orbit_blade", "center": "slash_hit"},
	"exori amp kor": {"cls": "knight", "strike": "cross_slash", "hit": "slash_hit", "link": "fx/chain_arc"},
	"exori ico": {"cls": "knight", "projectile": "fx/steel_charged", "size": 1.5, "tail": true, "hit": "cross_slash", "hit_size": 1.5},
	"exori mas": {"cls": "knight", "pattern": "rays", "piece": "rock", "size": 2.0, "center": "fx/steel_blast", "mark": "stun"},
	"exori min": {"cls": "knight", "pattern": "burst", "piece": "orbit_blade", "size": 1.3, "center": "slash_hit"},
	"exeta res": {"cls": "knight", "aura": "taunt"},
	"exura ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"exura med ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"utamo tempo": {"cls": "knight", "shield": "holy"},
	"utito tempo": {"cls": "knight", "status": "strength_up"},
	# Paladin: the archer, holy light.
	"exori san": {"cls": "paladin", "projectile": "holy_star", "size": 1.8, "tail": true, "hit": "fx/holy_hit"},
	"exevo mas san": {"cls": "paladin", "pattern": "rain", "piece": "holy_beam"},
	"exevo tempo mas san": {"cls": "paladin", "pattern": "spiral", "piece": "holy_star", "size": 1.8, "center": "fx/holy_break"},
	"exori con": {"cls": "paladin", "projectile": "spear", "size": 1.6, "tail": true, "hit": "spear_hit", "hit_size": 1.6},
	"exori mas san": {"cls": "paladin", "pattern": "cross", "piece": "holy_burst", "size": 1.2, "center": "fx/holy_break"},
	"exori min paladin": {"cls": "paladin", "pattern": "burst", "piece": "orbit_arrow", "size": 1.3, "center": "spear_hit"},
	"exura san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"exura gran san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"utori con": {"cls": "paladin", "status": "strength_up"},
	"utori hur": {"cls": "paladin", "status": "haste"},
	# Sorcerer: fire, energy and death.
	"exori vis": {"cls": "sorcerer", "projectile": "fx/spark_orb", "size": 1.4, "hit": "fx/lightning_strike"},
	"exevo gran mas flam": {"cls": "sorcerer", "pattern": "blast", "piece": "fx/fire_explosion"},
	"exevo gran mas vis": {"cls": "sorcerer", "pattern": "rain", "piece": "fx/lightning_strike"},
	"exevo vis lux": {"cls": "sorcerer", "pattern": "swell", "piece": "fx/storm_ring"},
	"exori flam": {"cls": "sorcerer", "projectile": "fx/fireball", "size": 1.6, "tail": true, "hit": "fx/fire_explosion"},
	"exori mort": {"cls": "sorcerer", "projectile": "wisp", "size": 2.0, "path": "weave", "tail": true, "hit": "soulfire"},
	"exura vita": {"cls": "sorcerer", "status": "heal", "plus": "heal_plus"},
	"utamo vita": {"cls": "sorcerer", "shield": "arcane"},
	# Druid: ice, earth and nature.
	"exori frigo": {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter"},
	"exevo frigo hur": {"cls": "druid", "pattern": "rays", "piece": "fx/ice_spikes", "size": 1.4, "center": "fx/frost_nova"},
	"exevo gran mas frigo": {"cls": "druid", "pattern": "rain", "piece": "fx/ice_spikes_large", "center": "fx/ice_burst", "ground": "fx/snow_swirl"},
	"exevo ulus tera": {"cls": "druid", "pattern": "spiral", "piece": "vine", "size": 1.6, "center": "fx/poison_cloud"},
	"exevo gran frigo hur": {"cls": "druid", "projectile": "fx/plasma_charged", "hit": "fx/ice_burst"},
	"exori moe ico": {"cls": "druid", "projectile": "fx/frost_crystal", "size": 1.3, "path": "lob", "hit": "fx/ice_spikes_large", "flash": "fx/plasma_muzzle_flash", "mark": "freeze"},
	"exori tera": {"cls": "druid", "projectile": "earth_glob", "size": 2.2, "path": "lob", "hit": "fx/acid_puddle"},
	"exura gran mas res": {"cls": "druid", "ring": "heal_plus", "status": "heal"},
	"exura sio": {"cls": "druid", "status": "heal", "plus": "heal_plus"},
	"utito dru": {"cls": "druid", "shield": "nature"},
	"utura sio": {"cls": "druid", "status": "heal", "plus": "heal_plus"},
}

## Spells with no line above, by element (SpellData.Element).
const ELEMENT_LOOKS := {
	SpellData.Element.PHYSICAL: {"cls": "knight", "projectile": "fx/steel_projectile", "hit": "fx/steel_impact", "strike": "cross_slash", "ring": "rock", "center": "fx/steel_blast", "shield": "holy"},
	SpellData.Element.FIRE: {"cls": "sorcerer", "projectile": "fx/fireball", "hit": "fx/fire_burst", "strike": "fx/flame_pillar_large", "ring": "fx/flame_pillar", "center": "fx/fire_explosion", "shield": "holy"},
	SpellData.Element.ENERGY: {"cls": "sorcerer", "projectile": "fx/spark_orb", "hit": "fx/thunder_burst", "strike": "fx/lightning_strike", "ring": "fx/crackle", "center": "fx/storm_ring", "shield": "arcane"},
	SpellData.Element.ICE: {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter", "strike": "fx/ice_spikes_large", "ring": "fx/ice_spikes", "center": "fx/frost_nova", "shield": "frost"},
	SpellData.Element.EARTH: {"cls": "druid", "projectile": "earth_glob", "hit": "fx/acid_splash", "strike": "fx/acid_puddle", "ring": "fx/acid_splash", "center": "fx/poison_cloud", "shield": "nature"},
	SpellData.Element.HOLY: {"cls": "paladin", "projectile": "holy_star", "hit": "fx/holy_hit", "strike": "holy_beam", "ring": "holy_star", "center": "fx/holy_break", "shield": "holy"},
	SpellData.Element.DEATH: {"cls": "sorcerer", "projectile": "fx/arcane_charged", "hit": "fx/void_blast", "strike": "fx/void_collapse", "ring": "fx/void_impact", "center": "fx/rune_ring", "shield": "arcane"},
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

## Power gathering around a boss that enters another phase.
const DEFAULT_WINDUP := "fx/arcane_windup"
const WINDUPS := {
	SpellData.Element.FIRE: "fx/fire_windup", SpellData.Element.ICE: "fx/ice_windup",
	SpellData.Element.ENERGY: "fx/lightning_windup",
}

## Sheets that stand on the ground: how many pixels of empty space are
## under their base, so the base lands on the spot they are played at.
const GROUNDED := {
	"flame": 0, "ice_spike": 0, "vine": 0, "rock": 0,
	"soulfire": 4, "holy_beam": 6, "heal": 8, "guard": 8, "rage": 8,
	"taunt": 8, "holy_aura": 8, "swift": 8, "mana_shield": 8, "nature_aura": 8,
	"fx/flame_pillar": 0, "fx/flame_pillar_large": 0, "fx/ice_spikes": 0, "fx/ice_spikes_large": 0,
	"fx/acid_splash": 0, "fx/acid_puddle": 0, "fx/lightning_strike": 0,
	"fx/burning_ground": 0, "fx/frost_crystal": 0,
}

static var _lasting_cache: Dictionary = {}


static func look_for(spell: SpellData) -> Dictionary:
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


static func sheet_path(look: Dictionary, sheet: String) -> String:
	if sheet.begins_with(SHARED_PREFIX):
		return SHARED_DIR + sheet.trim_prefix(SHARED_PREFIX) + ".png"
	return "res://abilities/spells/%s/effects/%s.png" % [look.get("cls", ""), sheet]


## Plays a sheet once at a point of parent's space and frees it at the end.
## delay holds it back a little, so a ring of pieces doesn't move as one.
static func play(parent: Node, look: Dictionary, sheet: String, at: Vector2,
		angle: float = 0.0, delay: float = 0.0, loop: bool = false) -> AnimatedSprite2D:
	if parent == null or not look.has("cls"):
		return null
	var ending: String = ENDINGS.get(sheet, "") if not loop else ""
	var sprite_frames := PixelEffect.frames(sheet_path(look, sheet), loop, "" if ending.is_empty() else sheet_path(look, ending))
	if sprite_frames == null:
		return null
	var sprite := PixelEffect.add(parent, sprite_frames, at)
	sprite.rotation = angle
	if GROUNDED.has(sheet):
		var size := sprite_frames.get_frame_texture("default", 0).get_height()
		sprite.offset = Vector2(0, -size / 2.0 + float(GROUNDED[sheet]))
	PixelEffect.start(sprite, delay)
	return sprite


## Where a projectile or a strike landed.
static func land(parent: Node, look: Dictionary, at: Vector2, delay: float = 0.0) -> void:
	if not look.has("hit"):
		return
	var sprite := play(parent, look, look["hit"], at, 0.0, delay)
	if sprite != null:
		sprite.scale = Vector2.ONE * float(look.get("hit_size", 1.0))


## Pieces all around a circle of the given radius.
static func ring(parent: Node, look: Dictionary, center: Vector2, radius: float, delay_step: float = 0.02) -> void:
	var sheet: String = look.get("ring", "")
	if sheet.is_empty() or radius <= 4.0:
		return
	var frames := PixelEffect.frames(sheet_path(look, sheet), false)
	if frames == null:
		return
	# Big pieces stand further apart.
	var gap := maxf(26.0, frames.get_frame_texture("default", 0).get_width() * 0.75)
	var count := clampi(roundi(TAU * radius / gap), 6, 30)
	var turn: bool = look.get("turn", false)
	for i in count:
		var a := TAU * float(i) / count
		var at := center + Vector2(cos(a), sin(a)) * radius
		play(parent, look, sheet, at, a + PI / 2.0 if turn else 0.0, delay_step * float(i % 6))


## The caster's own flash (and healing plus signs), following the caster.
static func on_caster(caster: Node2D, look: Dictionary, seconds: float = HEAL_SECONDS) -> void:
	if caster == null:
		return
	for kind in LASTING_PARTS:
		if look.has(kind):
			play_lasting(caster, kind, look[kind], seconds)
	if look.has("aura"):
		play(caster, look, look["aura"], Vector2.ZERO)
	if look.has("plus"):
		for i in 3:
			play(caster, look, look["plus"], Vector2(-10 + i * 10, -14 - (i % 2) * 6), 0.0, 0.08 * i)


## What an area spell leaves on the ground for a moment, spread inside it.
static func leave_on_ground(parent: Node, look: Dictionary, center: Vector2, radius: float) -> void:
	if not look.has("ground"):
		return
	for i in GROUND_PIECES:
		var angle := TAU * (float(i) + randf_range(0.0, 0.6)) / GROUND_PIECES
		var at := center + Vector2.from_angle(angle) * radius * randf_range(0.35, 0.8)
		var piece := play(parent, look, look["ground"], at, 0.0, 0.2 + 0.05 * i, true)
		if piece != null:
			# Under whoever walks over it.
			piece.z_index = 0
			PixelEffect.end_after(piece, 0.2 + 0.05 * i + GROUND_SECONDS)


## Marks someone the spell hurt with its element.
static func mark(who: Node2D, look: Dictionary) -> void:
	if look.has("mark") and not who.is_queued_for_deletion() and who.get_node_or_null("Lasting_" + look["mark"]) == null:
		play_lasting(who, "status", look["mark"], MARK_SECONDS)


## The arc from one enemy of a chain to the next.
static func link(parent: Node, look: Dictionary, from: Vector2, to: Vector2) -> void:
	if not look.has("link"):
		return
	var arc := play(parent, look, look["link"], (from + to) / 2.0, from.angle_to_point(to))
	if arc != null:
		arc.scale.x = from.distance_to(to) / float(arc.sprite_frames.get_frame_texture("default", 0).get_width())


## A boss gathering power, drawn around a figure this tall.
static func gather_power(who: Node2D, element: int, height: float) -> void:
	var sprite := play(who, {"cls": ""}, WINDUPS.get(element, DEFAULT_WINDUP), Vector2(0, -height * 0.5))
	if sprite != null:
		sprite.scale = Vector2.ONE * maxf(height / LASTING_FIGURE_HEIGHT, 1.0) * 1.4


## A shield or a mark that comes, stays for the given seconds and goes. Casting
## it again while it is up starts it over.
static func play_lasting(who: Node2D, kind: String, effect: String, seconds: float) -> LastingEffect:
	var node_name := "Lasting_" + effect
	var old := who.get_node_or_null(node_name)
	if old != null:
		old.name = node_name + "_old"
		old.queue_free()
	# Bosses are drawn bigger and say how big (BossBase.figure_size).
	var figure: Variant = who.get("figure_size")
	var size := 1.0
	if figure is Vector2 and (figure as Vector2).y > 0.0:
		size = maxf((figure as Vector2).y / LASTING_FIGURE_HEIGHT, 1.0)
	var sprite := LastingEffect.new()
	sprite.name = node_name
	sprite.sprite_frames = _lasting_frames(effect, LASTING_PARTS[kind])
	sprite.scale = Vector2.ONE * size
	sprite.position = Vector2(0.0, float(LASTING_CENTER_Y[kind]) * size)
	who.add_child(sprite)
	sprite.last(LASTING_PARTS[kind], seconds)
	if kind == "shield":
		sprite.answer_hits(who, SHARED_PREFIX + effect + "_hit")
	return sprite


static func _lasting_frames(effect: String, parts: Array) -> SpriteFrames:
	if _lasting_cache.has(effect):
		return _lasting_cache[effect]
	var out := SpriteFrames.new()
	for i in parts.size():
		out.add_animation(parts[i])
		out.set_animation_loop(parts[i], i == 1)
		out.set_animation_speed(parts[i], PixelEffect.FPS)
		PixelEffect.add_sheet(out, parts[i], "%s%s_%s.png" % [SHARED_DIR, effect, parts[i]])
	_lasting_cache[effect] = out
	return out
