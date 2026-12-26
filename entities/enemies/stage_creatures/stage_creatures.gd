class_name StageCreatures
## Which monsters live in a stage and what each one looks like, read from the
## same files the EnemyManager uses to spawn them.

const PROFILE_PATH := "res://world/stages/profiles/%s.tres"
const ROSTER_PATH := "res://entities/enemies/data/enemy_roster.json"
const FRAMES_DIRS: Array[String] = ["res://entities/enemies/animations/", "res://entities/bosses/animations/"]
const IDLE_ANIMATIONS: Array[StringName] = [&"idle", &"idledown", &"smallidledown"]
## The monsters with a scene of their own, for the stages whose profile asks for them.
## Every id is the monster's game_key in the server's home_monster.
const CLASSIC := [
	{"id": "mummy", "name": "Múmia", "scene": "res://entities/enemies/scenes/basic_enemy/basic_enemy.tscn"},
	{"id": "wizard", "name": "Mago", "scene": "res://entities/enemies/scenes/wizard_enemy/wizard_enemy.tscn"},
	{"id": "orc", "name": "Orc", "scene": "res://entities/enemies/scenes/orc/orc_enemy.tscn"},
	{"id": "bat", "name": "Morcego", "scene": "res://entities/enemies/scenes/bat_enemy/bat_enemy.tscn"},
	{"id": "demon", "name": "Demônio", "scene": "res://entities/enemies/scenes/demon/demon_enemy.tscn"},
	{"id": "bloodmonster", "name": "Monstro de Sangue", "scene": "res://entities/enemies/scenes/blood_monster/blood_monster_enemy.tscn"},
]

## The roster file, read once.
static var _roster: Dictionary = {}


## The stage's monsters: [{id, name, nature, health, picture, scale}].
static func monsters(stage_id: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var profile := load(PROFILE_PATH % stage_id) as EnemyStageProfile
	var residents := roster_of(profile)
	var balance := StageBalance.new(StageRegistry.level_of(stage_id), residents)
	for entry in residents:
		found.append(_from_roster(entry, balance))
	if profile.with_classics:
		for entry in CLASSIC:
			found.append(_from_scene(entry))
	return found


## The roster entries of the monsters of a stage's profile.
static func roster_of(profile: EnemyStageProfile) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var roster := roster_by_id()
	for id in profile.enemy_profile_ids:
		if roster.has(id):
			entries.append(roster[id])
		else:
			push_error("Unknown enemy profile '%s' in stage '%s'." % [id, profile.id])
	return entries


## The id of a monster in the stage; empty for a boss or anything else.
static func id_of(enemy: Node) -> String:
	if enemy is AnimatedEnemy:
		return (enemy as AnimatedEnemy).roster_id
	for entry in CLASSIC:
		if entry["scene"] == enemy.scene_file_path:
			return entry["id"]
	return ""


## The entry of CLASSIC with this id; empty for a monster of the roster.
static func classic(id: String) -> Dictionary:
	for entry in CLASSIC:
		if entry["id"] == id:
			return entry
	return {}


## What the player calls a monster of the stage; bosses have theirs in their data.
static func name_of(enemy: StageEnemy) -> String:
	var id := id_of(enemy)
	var entry: Dictionary = roster_by_id().get(id, classic(id))
	return str(entry.get("name", enemy.name))


## A still of a creature that is in the stage now.
static func picture_of(enemy: Node) -> Texture2D:
	if enemy is EnemyBase and (enemy as EnemyBase).enemy_data != null:
		return picture((enemy as EnemyBase).enemy_data.sprite_frames)
	var entry: Dictionary = roster_by_id().get(id_of(enemy), {})
	return picture(frames_for(str(entry.get("family", ""))), bool(entry.get("small", false)))


## The same for a monster that is not in the stage, by its id.
static func picture_by_id(id: String) -> Texture2D:
	var entry: Dictionary = roster_by_id().get(id, {})
	if not entry.is_empty():
		return picture(frames_for(str(entry.get("family", ""))), bool(entry.get("small", false)))
	var own := classic(id)
	return null if own.is_empty() else _from_scene(own)["picture"]


static func roster_by_id() -> Dictionary:
	if _roster.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
		if parsed is Array:
			for entry in parsed:
				if entry is Dictionary:
					_roster[str(entry.get("id", ""))] = entry
	return _roster


static func frames_for(family: String) -> SpriteFrames:
	for dir in FRAMES_DIRS:
		if ResourceLoader.exists(dir + family + ".tres"):
			return load(dir + family + ".tres") as SpriteFrames
	return null


## A still of a creature standing, without the empty space around it.
static func picture(frames: SpriteFrames, small: bool = false) -> Texture2D:
	if frames == null:
		return null
	var names := IDLE_ANIMATIONS.duplicate()
	if small:
		names.reverse()
	for anim in names:
		if frames.has_animation(anim) and frames.get_frame_count(anim) > 0:
			return trimmed(frames.get_frame_texture(anim, 0))
	return null


static func trimmed(texture: Texture2D) -> Texture2D:
	var image := texture.get_image() if texture != null else null
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	return ImageTexture.create_from_image(image.get_region(used)) if used.has_area() else texture


static func _from_roster(entry: Dictionary, balance: StageBalance) -> Dictionary:
	var frames := frames_for(str(entry.get("family", "")))
	var small := bool(entry.get("small", false))
	var size := EnemyAttackProfile.for_family(str(entry.get("family", "")), small).size
	return {
		"id": str(entry.get("id", "")),
		"name": str(entry.get("name", "")),
		"nature": StringName(str(entry["nature"])),
		"health": balance.health_of(entry),
		"picture": picture(frames, small),
		"scale": EnemyFigure.of(frames, "smallidledown" if small else "idledown", size).scale,
	}


static func _from_scene(entry: Dictionary) -> Dictionary:
	var enemy := (load(entry["scene"]) as PackedScene).instantiate()
	var health := float(enemy.get_node("HealthComponent").max_health)
	var still: Texture2D = null
	if enemy is StripEnemy:
		health = (enemy as StripEnemy).max_health
		still = _first_frame((enemy as StripEnemy).idle_strip, Vector2.ONE * StripEnemy.FRAME_SIZE)
	else:
		var sprite := enemy.get_node("Visuals/Texture") as Sprite2D
		still = _first_frame(sprite.texture, sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes))
	var nature: StringName = (enemy as EnemyBase).nature
	enemy.free()
	return {"id": entry["id"], "name": entry["name"], "nature": nature, "health": health, "picture": still, "scale": WalkingEnemy.DRAWN_SCALE}


static func _first_frame(strip: Texture2D, frame_size: Vector2) -> Texture2D:
	var frame := AtlasTexture.new()
	frame.atlas = strip
	frame.region = Rect2(Vector2.ZERO, frame_size)
	return trimmed(frame)
