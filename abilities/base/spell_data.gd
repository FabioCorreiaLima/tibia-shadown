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
	GRENADE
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
## A ring that spins around the caster for the whole stage once it is
## chosen (the Exori ring of each vocation). cooldown is the time between
## hits and area_radius the size of the ring.
@export var orbit: bool = false
