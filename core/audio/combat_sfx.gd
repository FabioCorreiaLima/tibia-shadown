class_name CombatSfx
## The sounds of attacks and spells, synthesized by tools/audio/build_combat_sfx.py
## into audio/combat/.  Each spell plays a sound when it is cast and another
## where it hits, picked by how it is cast and its element:
##   cast    cast_<element>, or wave_sweep (waves), grenade_tick (grenades),
##           buff_shimmer (buffs and stances), heal_chime (heals)
##   hit     impact_<element>, chain_zap on each jump of a chain, explosion
##           when a grenade blows up
## Basic attacks: sword_swing / sword_hit (Knight), bow_release / arrow_hit
## (Paladin), cast and impact of fire (Sorcerer) and ice (Druid).
##
## Sounds go to the SFX bus.  The same sound is not started more than
## MAX_VOICES times at once or twice within MIN_GAP_MS, so twelve bolts or a
## wave over a crowd don't stack into noise.

const DIR := "res://audio/combat/"
const MAX_VOICES := 3
const MIN_GAP_MS := 45
const ELEMENT_NAMES := ["physical", "fire", "energy", "ice", "earth", "holy", "death"]
## Loudness of each sound, in dB, against the hits and footsteps already in the game.
const VOLUME := {
	"sword_swing": -8.0, "sword_hit": -9.0, "bow_release": -8.0, "arrow_hit": -9.0,
	"wave_sweep": -9.0, "chain_zap": -12.0, "grenade_tick": -10.0, "explosion": -6.0,
	"buff_shimmer": -11.0, "heal_chime": -11.0,
}
const CAST_VOLUME := -9.0
const IMPACT_VOLUME := -10.0
## Monsters' spells are a little quieter than the player's.
const ENEMY_OFFSET_DB := -5.0

static var _streams: Dictionary = {}
static var _last_ms: Dictionary = {}
static var _voices: Dictionary = {}
## Names of sounds started, newest last (tests read it).
static var played: Array[String] = []


static func element_name(element: int) -> String:
	return ELEMENT_NAMES[clampi(element, 0, ELEMENT_NAMES.size() - 1)]


## The sound a spell makes when it is cast.
static func cast_sound(spell: SpellData) -> String:
	if spell == null:
		return "cast_physical"
	match spell.cast_type:
		SpellData.CastType.BUFF, SpellData.CastType.STANCE:
			return "buff_shimmer"
		SpellData.CastType.WAVE:
			return "wave_sweep"
		SpellData.CastType.GRENADE:
			return "grenade_tick"
	if spell.heal_amount > 0.0 and spell.damage <= 0.0:
		return "heal_chime"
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
	var stream := _stream(sound)
	if stream == null:
		return false
	_last_ms[sound] = now
	_voices[sound] = int(_voices.get(sound, 0)) + 1
	played.append(sound)
	if played.size() > 64:
		played.remove_at(0)
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = float(VOLUME.get(sound, CAST_VOLUME if sound.begins_with("cast_") else IMPACT_VOLUME)) + extra_db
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


static func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := DIR + sound + ".ogg"
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]
