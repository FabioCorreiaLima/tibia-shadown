class_name CombatSfx
## The sounds of attacks and spells, mixed from recordings by
## tools/audio/build_combat_sfx.py into audio/combat/. A spell plays one sound
## when it is cast, by how it is cast and its element, and another where it hits:
##   cast    cast_<element>, area_<element>, wave_<element>, grenade_fuse,
##           buff (buffs and stances) or heal
##   hit     impact_<element>, chain_zap on each jump of a chain, explosion
##           when a grenade blows up
## Basic attacks: sword_swing / sword_hit (Knight), bow_release / arrow_hit
## (Paladin), cast and impact of the element of the wand or rod (Sorcerer and Druid).
## Monsters that fall play monster_death; the player's wounds, player_hurt.
##
## Each sound has a few takes (<name>_1.ogg, <name>_2.ogg...), used in turns.
## They go to the SFX bus.  The same sound is not started more than
## MAX_VOICES times at once or twice within MIN_GAP_MS, so twelve bolts or a
## wave over a crowd don't stack into noise.

const DIR := "res://audio/combat/"
const MAX_VOICES := 3
const MIN_GAP_MS := 45
## How loud each sound is, in dB, by its name or the kind before the "_". The
## files are all equally loud; what repeats the most stays in the background.
const VOLUME := {
	"cast": -14.0, "impact": -13.0, "area": -9.0, "wave": -10.0,
	"sword_swing": -15.0, "sword_hit": -11.0, "bow_release": -14.0, "arrow_hit": -12.0,
	"monster_death": -17.0, "player_hurt": -10.0,
	"chain_zap": -14.0, "grenade_fuse": -14.0, "explosion": -8.0, "buff": -16.0, "heal": -17.0,
}
## Monsters' spells are a little quieter than the player's.
const ENEMY_OFFSET_DB := -5.0

## Name -> its takes.
static var _takes: Dictionary[String, Array] = {}
static var _last_ms: Dictionary = {}
static var _voices: Dictionary = {}
## Names of sounds started, newest last (tests read it).
static var played: Array[String] = []


static func element_name(element: int) -> String:
	return Elements.KEYS[clampi(element, 0, Elements.KEYS.size() - 1)]


## The sound a spell makes when it is cast.
static func cast_sound(spell: SpellData) -> String:
	if spell == null:
		return "cast_physical"
	if spell.heal_amount > 0.0 and spell.damage <= 0.0:
		return "heal"
	match spell.cast_type:
		SpellData.CastType.BUFF, SpellData.CastType.STANCE:
			return "buff"
		SpellData.CastType.AREA:
			return "area_" + element_name(spell.element)
		SpellData.CastType.WAVE:
			return "wave_" + element_name(spell.element)
		SpellData.CastType.GRENADE:
			return "grenade_fuse"
	return "cast_" + element_name(spell.element)


static func impact_sound(spell: SpellData) -> String:
	if spell == null:
		return "impact_physical"
	return "impact_" + element_name(spell.element)


## Plays a sound at a place in the world.  `from` is any node in the tree.
static func play(from: Node, sound: String, at: Vector2, extra_db := 0.0) -> bool:
	if from == null or not from.is_inside_tree():
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(sound, -100000)) < MIN_GAP_MS:
		return false
	if int(_voices.get(sound, 0)) >= MAX_VOICES:
		return false
	var takes := takes_of(sound)
	if takes.is_empty():
		return false
	_last_ms[sound] = now
	_voices[sound] = int(_voices.get(sound, 0)) + 1
	played.append(sound)
	if played.size() > 64:
		played.remove_at(0)
	var player := AudioStreamPlayer2D.new()
	player.stream = takes.pick_random()
	player.bus = &"SFX"
	player.volume_db = _volume_of(sound) + extra_db
	player.pitch_scale = randf_range(0.94, 1.06)
	player.max_distance = 900.0
	player.position = at
	player.finished.connect(_on_finished.bind(player, sound))
	from.get_tree().root.add_child(player)
	player.play()
	return true


static func _on_finished(player: AudioStreamPlayer2D, sound: String) -> void:
	_voices[sound] = maxi(0, int(_voices.get(sound, 1)) - 1)
	player.queue_free()


static func _volume_of(sound: String) -> float:
	return VOLUME[sound] if VOLUME.has(sound) else VOLUME[sound.get_slice("_", 0)]


static func takes_of(sound: String) -> Array:
	if not _takes.has(sound):
		var takes: Array[AudioStream] = []
		while ResourceLoader.exists("%s%s_%d.ogg" % [DIR, sound, takes.size() + 1]):
			takes.append(load("%s%s_%d.ogg" % [DIR, sound, takes.size() + 1]))
		if takes.is_empty():
			push_error("There is no sound '%s'." % sound)
		_takes[sound] = takes
	return _takes[sound]
