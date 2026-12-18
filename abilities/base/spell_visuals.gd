extends RefCounted
class_name SpellVisuals
## Which pixel-art effect each vocation spell shows, and helpers that play
## them. The sheets are in abilities/spells/<class>/effects/ (one row of
## square frames, drawn by tools/sprites/spell_fx/build.py).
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

const FPS := 12.0

const LOOKS := {
	# Knight: steel, blood and guard.
	"exori hur": {"cls": "knight", "projectile": "orbit_blade", "hit": "slash_hit"},
	"exori": {"cls": "knight", "ring": "slash", "turn": true, "center": "slash_hit"},
	"exori amp kor": {"cls": "knight", "strike": "cross_slash", "hit": "slash_hit"},
	"exori ico": {"cls": "knight", "projectile": "orbit_blade", "hit": "cross_slash"},
	"exori mas": {"cls": "knight", "ring": "rock", "center": "dust_hit"},
	"exori min": {"cls": "knight", "ring": "slash", "turn": true, "center": "slash_hit"},
	"exeta res": {"cls": "knight", "aura": "taunt"},
	"exura ico": {"cls": "knight", "aura": "heal", "plus": "heal_plus"},
	"exura med ico": {"cls": "knight", "aura": "heal", "plus": "heal_plus"},
	"utamo tempo": {"cls": "knight", "aura": "guard"},
	"utito tempo": {"cls": "knight", "aura": "rage"},
	# Paladin: the archer, holy light.
	"exori san": {"cls": "paladin", "projectile": "holy_star", "hit": "holy_star"},
	"exevo mas san": {"cls": "paladin", "ring": "holy_star", "center": "holy_burst"},
	"exevo tempo mas san": {"cls": "paladin", "ring": "holy_star", "center": "holy_burst"},
	"exori con": {"cls": "paladin", "projectile": "spear", "hit": "spear_hit"},
	"exori mas san": {"cls": "paladin", "ring": "holy_star", "center": "holy_burst"},
	"exori min paladin": {"cls": "paladin", "ring": "orbit_arrow", "turn": true, "center": "spear_hit"},
	"exura san": {"cls": "paladin", "aura": "heal", "plus": "heal_plus"},
	"exura gran san": {"cls": "paladin", "aura": "heal", "plus": "heal_plus"},
	"utori con": {"cls": "paladin", "aura": "holy_aura"},
	"utori hur": {"cls": "paladin", "aura": "swift"},
	# Sorcerer: fire, energy and death.
	"exori vis": {"cls": "sorcerer", "projectile": "energy_bolt", "hit": "energy_hit"},
	"exevo gran mas flam": {"cls": "sorcerer", "ring": "flame", "center": "fire_fall"},
	"exevo gran mas vis": {"cls": "sorcerer", "ring": "spark", "center": "energy_hit"},
	"exevo vis lux": {"cls": "sorcerer", "ring": "spark", "center": "energy_hit"},
	"exori flam": {"cls": "sorcerer", "projectile": "fireball", "hit": "fire_hit"},
	"exori mort": {"cls": "sorcerer", "projectile": "wisp", "hit": "death_hit"},
	"exura vita": {"cls": "sorcerer", "aura": "heal", "plus": "heal_plus"},
	"utamo vita": {"cls": "sorcerer", "aura": "mana_shield"},
	# Druid: ice, earth and nature.
	"exori frigo": {"cls": "druid", "projectile": "ice_shard", "hit": "ice_hit"},
	"exevo frigo hur": {"cls": "druid", "ring": "ice_spike", "center": "ice_hit"},
	"exevo gran mas frigo": {"cls": "druid", "ring": "ice_spike", "center": "ice_fall"},
	"exevo ulus tera": {"cls": "druid", "ring": "vine", "center": "earth_hit"},
	"exori moe ico": {"cls": "druid", "projectile": "icicle", "hit": "ice_hit"},
	"exori tera": {"cls": "druid", "projectile": "earth_glob", "hit": "earth_hit"},
	"exura gran mas res": {"cls": "druid", "ring": "heal_plus", "aura": "heal"},
	"exura sio": {"cls": "druid", "aura": "heal", "plus": "heal_plus"},
	"utito dru": {"cls": "druid", "aura": "nature_aura"},
	"utura sio": {"cls": "druid", "aura": "heal", "plus": "heal_plus"},
}

## Sheets that stand on the ground: how many pixels of empty space are
## under their base, so the base lands on the spot they are played at.
const GROUNDED := {
	"flame": 0, "ice_spike": 0, "vine": 0, "rock": 0,
	"soulfire": 4, "holy_beam": 6, "heal": 8, "guard": 8, "rage": 8,
	"taunt": 8, "holy_aura": 8, "swift": 8, "mana_shield": 8, "nature_aura": 8,
}

static var _frames_cache: Dictionary = {}


static func look_for(spell: SpellData) -> Dictionary:
	if spell == null:
		return {}
	return LOOKS.get(spell.spell_name, {})


static func sheet_path(look: Dictionary, sheet: String) -> String:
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
static func on_caster(caster: Node2D, look: Dictionary) -> void:
	if caster == null:
		return
	if look.has("aura"):
		play(caster, look, look["aura"], Vector2.ZERO)
	if look.has("plus"):
		for i in 3:
			play(caster, look, look["plus"], Vector2(-10 + i * 10, -14 - (i % 2) * 6), 0.0, 0.08 * i)
