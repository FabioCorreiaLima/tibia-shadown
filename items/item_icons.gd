class_name ItemIcons
extends RefCounted
## The picture of each item: a still one, or a moving one for those listed in
## moving_icons.json (made by tools/items/animate_icons.py).

## One folder per kind of item.
const DIRS := ["res://items/weapons/", "res://items/equipment/", "res://items/consumables/", "res://items/materials/"]
const TIMES_PATH := "res://items/data/moving_icons.json"
## The strip of pictures of a moving icon is named "<item>_frames".
const STRIP := "_frames"

## Item -> {frame, rest}, the time of its pictures.
static var _times: Dictionary = {}
## Item -> its moving picture, made the first time it is shown.
static var _moving: Dictionary = {}


## The same moving picture for every place that shows it; null for an item without one.
static func of(item_id: String) -> Texture2D:
	if _times.is_empty():
		_times = JSON.parse_string(FileAccess.get_file_as_string(TIMES_PATH))
	if not _times.has(item_id):
		return _file(item_id)
	if not _moving.has(item_id):
		_moving[item_id] = _animate(_file(item_id + STRIP), _times[item_id])
	return _moving[item_id]


static func _file(file: String) -> Texture2D:
	for dir: String in DIRS:
		var path := dir + file + ".png"
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


## `strip` has the pictures side by side; the first one stays `rest` seconds more.
static func _animate(strip: Texture2D, times: Dictionary) -> AnimatedTexture:
	var image := strip.get_image()
	var side := image.get_height()
	var moving := AnimatedTexture.new()
	moving.frames = image.get_width() / side
	for frame in moving.frames:
		moving.set_frame_texture(frame, ImageTexture.create_from_image(image.get_region(Rect2i(frame * side, 0, side, side))))
		moving.set_frame_duration(frame, float(times["frame"]) + (float(times["rest"]) if frame == 0 else 0.0))
	return moving
