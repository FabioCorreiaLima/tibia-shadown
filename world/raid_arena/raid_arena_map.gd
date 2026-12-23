class_name RaidArenaMap
extends DuelArenaMap
## Where the boss of the invasion waits: burnt stone crossed by fire, obelisks
## where the server has its pillars, and the bones of who came before.

const OBELISK := preload("res://world/raid_arena/art/ember_obelisk.png")
const PROPS := "res://world/prefabs/props/art/%s.png"
const CRACKED := "fire_fissure"
## Distance from the middle to the ring of fire, and how wide it is.
const FIRE_RING := 214.0
const FIRE_WIDTH := 9.0
## Rays of fire from the ring to the middle.
const RAYS := 6
const RAY_WIDTH := 8.0
const RAY_START := 86.0
const PILLAR := 32.0
## What lies on the ground: picture and place, as a share of the arena.
const REMAINS := [
	["undead_dragon_skull", Vector2(0.12, 0.2)], ["undead_skulls", Vector2(0.87, 0.19)],
	["ember_rock", Vector2(0.09, 0.52)], ["bones", Vector2(0.36, 0.24)], ["skull_pile", Vector2(0.92, 0.5)],
	["undead_bones", Vector2(0.64, 0.86)], ["bones", Vector2(0.72, 0.55)], ["cursed_bones", Vector2(0.11, 0.86)],
	["bone_spikes", Vector2(0.88, 0.9)], ["ember_rock", Vector2(0.5, 0.15)], ["bones", Vector2(0.27, 0.72)],
]
const DUSK := Color(0.72, 0.6, 0.62)
const EMBER := Color("#FF8A4A")


func _init() -> void:
	floor_terrain = "basalt"
	wall_terrain = "dark_wall"
	outside_terrain = "chasm"
	y_sort_enabled = true


func setup(map: Dictionary) -> void:
	super.setup(map)
	var dusk := CanvasModulate.new()
	dusk.color = DUSK
	add_child(dusk)
	for wall in _walls:
		if wall.size.x <= PILLAR and wall.size.y <= PILLAR:
			_add_obelisk(wall)
	for remain: Array in REMAINS:
		_add_picture(load(PROPS % remain[0]), size * remain[1])
	_add_light(size / 2.0, 3.4, 0.5)
	_add_embers()


## Under an obelisk there is floor; the server's block is its foot.
func _terrain_at(middle: Vector2) -> String:
	for wall in _walls:
		if wall.has_point(middle):
			return wall_terrain if maxf(wall.size.x, wall.size.y) > PILLAR else floor_terrain
	return CRACKED if _is_on_fire(middle - size / 2.0) else floor_terrain


func _is_on_fire(from_center: Vector2) -> bool:
	var distance := from_center.length()
	if absf(distance - FIRE_RING) < FIRE_WIDTH:
		return true
	if distance < RAY_START or distance > FIRE_RING:
		return false
	var step := TAU / RAYS
	var off := fposmod(from_center.angle() + step / 2.0, step) - step / 2.0
	return absf(sin(off)) * distance < RAY_WIDTH


func _add_obelisk(wall: Rect2) -> void:
	var foot := Vector2(wall.get_center().x, wall.end.y)
	add_child(_shadow(foot + Vector2(0, -6)))
	var sprite := _add_picture(OBELISK, foot)
	sprite.scale = Vector2.ONE * (wall.size.x / OBELISK.get_width()) * 1.15
	_add_light(foot + Vector2(0, -36), 0.9, 0.8)


## Stands a picture with its foot here, so whoever is further down covers it.
func _add_picture(texture: Texture2D, foot: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -texture.get_height() / 2.0)
	sprite.position = foot
	add_child(sprite)
	return sprite


func _shadow(at: Vector2) -> Node2D:
	var shadow := TownSprites.shadow(20.0)
	shadow.position = at
	return shadow


func _add_light(at: Vector2, scale_by: float, energy: float) -> void:
	var light := PointLight2D.new()
	light.texture = PortalGate.light_texture()
	light.texture_scale = scale_by
	light.color = EMBER
	light.energy = energy
	light.position = at
	add_child(light)


## Sparks that rise from the cracks.
func _add_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.name = "Embers"
	embers.amount = 36
	embers.lifetime = 3.5
	embers.preprocess = 3.5
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = size / 2.0
	embers.position = size / 2.0
	embers.z_index = 25
	embers.direction = Vector2.UP
	embers.spread = 25.0
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 10.0
	embers.initial_velocity_max = 26.0
	embers.scale_amount_min = 1.0
	embers.scale_amount_max = 2.2
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("#FFD27A"), Color(EMBER, 0.0)])
	embers.color_ramp = fade
	add_child(embers)
