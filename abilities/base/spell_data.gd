extends GameData
class_name SpellData

enum CastType {
	TARGET,
	AREA,
	WAVE,
	PROJECTILE,
	BUFF,
	STANCE,
	## Hits the target, then jumps to the nearest enemies one after another.
	CHAIN,
	## Marks the ground at the target and blows up there after a few seconds.
	GRENADE,
	## Stays around the caster while it lasts and hurts whoever is near, beat by beat.
	FIELD,
	## Never cast: what it gives (boons) is on while the spell is learned.
	PASSIVE,
	## Brings a companion (SpellCompanion) that stays while the spell is learned.
	SUMMON
}

enum Element {
	PHYSICAL,
	FIRE,
	ENERGY,
	ICE,
	EARTH,
	HOLY,
	DEATH
}

@export var spell_name: String = ""
@export var icon: Texture2D
@export_range(0.0, 10000.0, 0.1) var mana_cost: float = 0.0
@export_range(0.0, 3600.0, 0.05) var cooldown: float = 1.0
@export_range(0.0, 10000.0, 0.1) var damage: float = 0.0
@export_range(0.0, 10000.0, 0.1) var heal_amount: float = 0.0
## In a stage the spell heals this share of the whole life instead of
## heal_amount, so it is worth the same at every level. Every heal is 1% for
## each second of its recharge, so no vocation heals more than another.
@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.0
@export_range(1, 100, 1) var level_required: int = 1
@export var cast_type: CastType = CastType.PROJECTILE
@export var element: Element = Element.PHYSICAL
@export var effect_scene: PackedScene
@export_range(0.05, 120.0, 0.05) var duration: float = 0.5
@export_range(1.0, 2000.0, 1.0) var area_radius: float = 48.0
@export_range(1.0, 3000.0, 1.0) var projectile_speed: float = 300.0
@export_range(0.0, 10.0, 0.05) var damage_buff_multiplier: float = 1.0
@export_range(0.0, 1000.0, 0.1) var defense_buff: float = 0.0
@export_range(0.0, 10.0, 0.05) var speed_buff_multiplier: float = 1.0
@export var taunt_targets: bool = false
@export var support_target_group: StringName = Groups.PLAYER
@export var unlocked_by_default: bool = true
## How many shots a PROJECTILE spell fires at once (each at its own enemy
## when there are enough of them).
@export_range(1, 10, 1) var projectile_count: int = 1
## How many times a CHAIN spell jumps after its first hit.
@export_range(0, 20, 1) var chain_jumps: int = 3
## The list's star texts (stars 1 to 5): star 1 is what the spell does, the
## others are its improvements in a stage.
@export var power_ups: PackedStringArray = PackedStringArray()
## What stars 2 to 5 do, one Dictionary each, in order. Keys (all optional):
## "damage" (share of the base damage added, 0.1 = +10%), "area" (the same for
## the radius), "cooldown" (seconds
## taken off), "projectiles" (extra shots), "speed" (share of the base shot
## speed added), "chain_hits" (extra chain jumps), "heal" (share of the base
## healing added), "buff" (share of what the buff gives added) and "duration"
## (seconds more). Empty: the spell doesn't go into a stage.
@export var star_effects: Array[Dictionary] = []
## What a PASSIVE spell gives at one star, by the names of SpellBoons; its
## stars add to the same names.
@export var boons: Dictionary[String, float] = {}
## Only a supreme spell has these: the spell it takes the place of in a stage,
## once that one has every star, and the one that must be learned with it.
@export var evolves_from: SpellData
@export var evolves_with: SpellData


## Whether the spell improves star by star (the list's power-ups).
func has_stars() -> bool:
	return not star_effects.is_empty()


## Highest star the spell can reach (1 = just learned).
func max_stars() -> int:
	return 1 + star_effects.size()


## A stage never offers it as a new spell, only in place of the one it grew from.
func is_supreme() -> bool:
	return evolves_from != null


## Whether the spell is there all the time, with nothing to cast.
func is_always_on() -> bool:
	return cast_type in [CastType.PASSIVE, CastType.SUMMON]


## What helps the character instead of being thrown at someone: heals, buffs,
## fields and companions. In a stage they have slots of their own.
func is_support() -> bool:
	return damage <= 0.0 or cast_type in [CastType.FIELD, CastType.SUMMON]
