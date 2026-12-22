class_name PortalEffects
extends RefCounted
## The portals pack (effects/sprites/portals): portals and their rune circles
## in four colours, the beam of who travels, and how a boss arrives.

const DIR := "res://effects/sprites/portals/"
const DEFAULT_THEME := "arcane"
const THEMES := ["arcane", "verdant", "ember", "tide"]
## How many glyphs of each theme there are (<theme>_rune_1, _2, _3).
const GLYPHS := 3

## A boss tears the air open and lands on a warning, in its element's colours.
const DEFAULT_ARRIVAL := {"rift": "abyssal", "spawn": "hexed"}
const ARRIVALS := {
	SpellData.Element.FIRE: {"rift": "solar", "spawn": "danger"},
	SpellData.Element.HOLY: {"rift": "solar", "spawn": "danger"},
	SpellData.Element.PHYSICAL: {"rift": "abyssal", "spawn": "danger"},
	SpellData.Element.ENERGY: {"rift": "starlit", "spawn": "hexed"},
	SpellData.Element.ICE: {"rift": "starlit", "spawn": "frostbite"},
	SpellData.Element.EARTH: {"rift": "ichor", "spawn": "toxic"},
}
## The rift opens for this long before the boss steps out.
const ARRIVAL_SECONDS := 1.1


static func path(sheet: String) -> String:
	return DIR + sheet + ".png"


## `ending` is another sheet played right after the first.
static func play(parent: Node, sheet: String, at: Vector2, loop: bool = false, ending: String = "") -> AnimatedSprite2D:
	var sprite_frames := PixelEffect.frames(path(sheet), loop, "" if ending.is_empty() else path(ending))
	if sprite_frames == null:
		return null
	var sprite := PixelEffect.add(parent, sprite_frames, at)
	sprite.play()
	return sprite


## The beam of someone leaving or arriving; `feet` is where they stand.
static func teleport(parent: Node, theme: String, feet: Vector2) -> AnimatedSprite2D:
	# The beam's ring is drawn at the bottom of the frame.
	return play(parent, "%s_teleport" % theme, feet + Vector2(0, -24))


## Opens a rift behind a boss, marks the ground and lets it show up. The boss
## can be hit at once, but it only moves when it is all there.
static func boss_arrival(boss: Node2D, element: int, height: float) -> void:
	var parent := boss.get_parent()
	if parent == null:
		return
	var look: Dictionary = ARRIVALS.get(element, DEFAULT_ARRIVAL)
	var size := maxf(height / 40.0, 1.0)
	var rift := play(parent, "%s_rift_open" % look["rift"], Vector2.ZERO, false, "%s_rift_close" % look["rift"])
	rift.global_position = boss.global_position + Vector2(0, -height * 0.5)
	rift.scale = Vector2.ONE * size
	# Behind the boss, like everything that stands further up.
	rift.z_index = 0
	var warning := play(parent, "%s_spawn_warning" % look["spawn"], Vector2.ZERO, false, "%s_spawn_pop" % look["spawn"])
	# The mark on the ground is 24 px under the middle of the frame.
	warning.global_position = boss.global_position + Vector2(0, -24)
	boss.modulate.a = 0.0
	boss.set_physics_process(false)
	var show_up := boss.create_tween()
	show_up.tween_interval(ARRIVAL_SECONDS - 0.4)
	show_up.tween_property(boss, "modulate:a", 1.0, 0.4)
	show_up.tween_callback(boss.set_physics_process.bind(true))
