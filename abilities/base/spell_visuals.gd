class_name SpellVisuals
extends RefCounted
## Plays the pictures of the spells; SpellLooks says which ones each spell has.

const SHARED_DIR := "res://effects/sprites/spells/"
const SHARED_PREFIX := "fx/"
## Healing is over at once; its marks stay this long.
const HEAL_SECONDS := 1.2
const MARK_SECONDS := 0.9
## Where a blow lands on someone, from the feet.
const CHEST := Vector2(0, -12)
## What an area leaves on the ground: how many, and for how long.
const GROUND_PIECES := 5
const GROUND_SECONDS := 1.0
## Over the floor of the stage and under everyone on it.
const GROUND_LAYER := -1
## A boss this tall gets the usual size.
const FIGURE_HEIGHT := 48.0
const WINDUP_SCALE := 1.4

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
	"holy_beam": 6, "arrow_rain": 43, "heal": 8, "guard": 8, "rage": 8,
	"holy_aura": 8, "swift": 8, "mana_shield": 8, "nature_aura": 8,
	"fx/flame_pillar": 0, "fx/flame_pillar_large": 0, "fx/ice_spikes": 0, "fx/ice_spikes_large": 0,
	"fx/acid_splash": 0, "fx/acid_puddle": 0, "fx/lightning_strike": 0,
	"fx/burning_ground": 0, "fx/frost_crystal": 0,
}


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
	var ending: String = SpellLooks.ENDINGS.get(sheet, "") if not loop else ""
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
	for kind: String in LastingEffect.PARTS:
		if look.has(kind):
			LastingEffect.put_on(caster, kind, look[kind], seconds)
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
			piece.z_index = GROUND_LAYER
			PixelEffect.end_after(piece, 0.2 + 0.05 * i + GROUND_SECONDS)


## Marks someone the spell hurt with its element.
static func mark(who: Node2D, look: Dictionary) -> void:
	if look.has("mark") and not who.is_queued_for_deletion() and not LastingEffect.is_on(who, look["mark"]):
		LastingEffect.put_on(who, "status", look["mark"], MARK_SECONDS)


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
		sprite.scale = Vector2.ONE * maxf(height / FIGURE_HEIGHT, 1.0) * WINDUP_SCALE
