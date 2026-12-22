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
##   hit:        played where a projectile or a strike lands
##   strike:     played on the target of a single-target spell
##   ring:       small sheet repeated around the caster at the spell's radius
##   turn:       ring pieces face along the circle (sword swings)
##   center:     played once on the caster's spot
##   aura:       played on the caster and follows them
##   plus:       a few of these rise from the caster (healing)
##   shield:     a bubble around the caster while the spell lasts:
##               fx/<name>_raise, _bubble (loop), _break
##   status:     marks around the caster while the spell lasts:
##               fx/<name>_start, _loop (loop), _end

const FPS := 12.0
const SHARED_DIR := "res://effects/sprites/spells/"
const SHARED_PREFIX := "fx/"
## Healing is over at once; its marks stay this long.
const HEAL_SECONDS := 1.2
## The three sheets of an effect that lasts: how it comes, stays and goes.
const LASTING_PARTS := {"shield": ["raise", "bubble", "break"], "status": ["start", "loop", "end"]}
## Middle of a lasting effect above the feet of someone this tall.
const LASTING_CENTER_Y := {"shield": -16.0, "status": -24.0}
const LASTING_FIGURE_HEIGHT := 48.0

const LOOKS := {
	# Knight: steel, blood and guard.
	"exori hur": {"cls": "knight", "projectile": "orbit_blade", "hit": "fx/steel_impact"},
	"exori": {"cls": "knight", "ring": "slash", "turn": true, "center": "slash_hit"},
	"exori amp kor": {"cls": "knight", "strike": "cross_slash", "hit": "slash_hit"},
	"exori ico": {"cls": "knight", "projectile": "orbit_blade", "hit": "fx/steel_impact"},
	"exori mas": {"cls": "knight", "ring": "rock", "center": "fx/steel_blast"},
	"exori min": {"cls": "knight", "ring": "slash", "turn": true, "center": "slash_hit"},
	"exeta res": {"cls": "knight", "aura": "taunt"},
	"exura ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"exura med ico": {"cls": "knight", "status": "heal", "plus": "heal_plus"},
	"utamo tempo": {"cls": "knight", "shield": "holy"},
	"utito tempo": {"cls": "knight", "status": "strength_up"},
	# Paladin: the archer, holy light.
	"exori san": {"cls": "paladin", "projectile": "holy_star", "hit": "fx/holy_hit"},
	"exevo mas san": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
	"exevo tempo mas san": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
	"exori con": {"cls": "paladin", "projectile": "fx/steel_projectile", "hit": "fx/steel_impact"},
	"exori mas san": {"cls": "paladin", "ring": "holy_star", "center": "fx/holy_break"},
	"exori min paladin": {"cls": "paladin", "ring": "orbit_arrow", "turn": true, "center": "spear_hit"},
	"exura san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"exura gran san": {"cls": "paladin", "status": "heal", "plus": "heal_plus"},
	"utori con": {"cls": "paladin", "status": "strength_up"},
	"utori hur": {"cls": "paladin", "status": "haste"},
	# Sorcerer: fire, energy and death.
	"exori vis": {"cls": "sorcerer", "projectile": "fx/spark_orb", "hit": "fx/thunder_burst"},
	"exevo gran mas flam": {"cls": "sorcerer", "ring": "fx/flame_pillar", "center": "fx/fire_explosion"},
	"exevo gran mas vis": {"cls": "sorcerer", "ring": "fx/crackle", "center": "fx/thunder_burst"},
	"exevo vis lux": {"cls": "sorcerer", "ring": "fx/crackle", "center": "fx/storm_ring"},
	"exori flam": {"cls": "sorcerer", "projectile": "fx/fireball", "hit": "fx/fire_burst"},
	"exori mort": {"cls": "sorcerer", "projectile": "fx/void_projectile", "hit": "fx/void_blast"},
	"exura vita": {"cls": "sorcerer", "status": "heal", "plus": "heal_plus"},
	"utamo vita": {"cls": "sorcerer", "shield": "arcane"},
	# Druid: ice, earth and nature.
	"exori frigo": {"cls": "druid", "projectile": "fx/ice_shard", "hit": "fx/ice_shatter"},
	"exevo frigo hur": {"cls": "druid", "ring": "fx/ice_spikes", "center": "fx/frost_nova"},
	"exevo gran mas frigo": {"cls": "druid", "ring": "fx/ice_spikes", "center": "fx/ice_burst"},
	"exevo ulus tera": {"cls": "druid", "ring": "vine", "center": "fx/poison_cloud"},
	"exori moe ico": {"cls": "druid", "projectile": "icicle", "hit": "fx/ice_burst"},
	"exori tera": {"cls": "druid", "projectile": "earth_glob", "hit": "fx/acid_splash"},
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
	SpellData.Element.DEATH: {"cls": "sorcerer", "projectile": "fx/arcane_missile", "hit": "fx/void_blast", "strike": "fx/void_collapse", "ring": "fx/void_impact", "center": "fx/rune_ring", "shield": "arcane"},
}

## Sheets that stand on the ground: how many pixels of empty space are
## under their base, so the base lands on the spot they are played at.
const GROUNDED := {
	"flame": 0, "ice_spike": 0, "vine": 0, "rock": 0,
	"soulfire": 4, "holy_beam": 6, "heal": 8, "guard": 8, "rage": 8,
	"taunt": 8, "holy_aura": 8, "swift": 8, "mana_shield": 8, "nature_aura": 8,
	"fx/flame_pillar": 0, "fx/flame_pillar_large": 0, "fx/ice_spikes": 0, "fx/ice_spikes_large": 0,
	"fx/acid_splash": 0, "fx/acid_puddle": 0, "fx/lightning_strike": 0,
}

static var _frames_cache: Dictionary = {}


static func look_for(spell: SpellData) -> Dictionary:
	if spell == null:
		return {}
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


static func frames(path: String, loop: bool) -> SpriteFrames:
	var key := "%s|%s" % [path, loop]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var texture := load(path) as Texture2D
	if texture == null:
		return null
	var size := texture.get_height()
	var out := SpriteFrames.new()
	out.set_animation_loop("default", loop)
	out.set_animation_speed("default", FPS)
	for i in int(texture.get_width() / size):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(i * size, 0, size, size)
		out.add_frame("default", frame)
	_frames_cache[key] = out
	return out


## Plays a sheet once at a point of parent's space and frees it at the end.
## delay holds it back a little, so a ring of pieces doesn't move as one.
static func play(parent: Node, look: Dictionary, sheet: String, at: Vector2,
		angle: float = 0.0, delay: float = 0.0, loop: bool = false) -> AnimatedSprite2D:
	if parent == null or not look.has("cls"):
		return null
	var sprite_frames := frames(sheet_path(look, sheet), loop)
	if sprite_frames == null:
		return null
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = sprite_frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 2
	sprite.position = at
	sprite.rotation = angle
	if GROUNDED.has(sheet):
		var size := sprite_frames.get_frame_texture("default", 0).get_height()
		sprite.offset = Vector2(0, -size / 2.0 + float(GROUNDED[sheet]))
	if not loop:
		sprite.animation_finished.connect(sprite.queue_free)
	parent.add_child(sprite)
	if delay > 0.0:
		sprite.visible = false
		sprite.get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(sprite):
				sprite.visible = true
				sprite.play()
		)
	else:
		sprite.play()
	return sprite


## Pieces all around a circle of the given radius.
static func ring(parent: Node, look: Dictionary, center: Vector2, radius: float, delay_step: float = 0.02) -> void:
	var sheet: String = look.get("ring", "")
	if sheet.is_empty() or radius <= 4.0:
		return
	var count := clampi(roundi(TAU * radius / 26.0), 6, 30)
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


## A shield or a mark that comes, stays for the given seconds and goes. Casting
## it again while it is up starts it over.
static func play_lasting(who: Node2D, kind: String, effect: String, seconds: float) -> AnimatedSprite2D:
	var node_name := "Lasting_" + effect
	var old := who.get_node_or_null(node_name)
	if old != null:
		old.name = node_name + "_old"
		old.queue_free()
	var parts: Array = LASTING_PARTS[kind]
	var sprite := AnimatedSprite2D.new()
	sprite.name = node_name
	sprite.sprite_frames = _lasting_frames(effect, parts)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 2
	# Bosses are drawn bigger and say how big (BossBase.figure_size).
	var figure: Variant = who.get("figure_size")
	var size := 1.0
	if figure is Vector2 and (figure as Vector2).y > 0.0:
		size = maxf((figure as Vector2).y / LASTING_FIGURE_HEIGHT, 1.0)
	sprite.scale = Vector2.ONE * size
	sprite.position = Vector2(0.0, float(LASTING_CENTER_Y[kind]) * size)
	who.add_child(sprite)
	sprite.play(parts[0])
	sprite.animation_finished.connect(func() -> void:
		if sprite.animation == parts[0]:
			sprite.play(parts[1])
		else:
			sprite.queue_free()
	)
	var stay := sprite.create_tween()
	stay.tween_interval(maxf(seconds, 0.6))
	stay.tween_callback(sprite.play.bind(parts[2]))
	return sprite


static func _lasting_frames(effect: String, parts: Array) -> SpriteFrames:
	if _frames_cache.has(effect):
		return _frames_cache[effect]
	var out := SpriteFrames.new()
	for i in parts.size():
		var one := frames("%s%s_%s.png" % [SHARED_DIR, effect, parts[i]], i == 1)
		out.add_animation(parts[i])
		out.set_animation_loop(parts[i], i == 1)
		out.set_animation_speed(parts[i], FPS)
		for f in one.get_frame_count("default"):
			out.add_frame(parts[i], one.get_frame_texture("default", f))
	_frames_cache[effect] = out
	return out
