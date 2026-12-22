class_name ChestOpening
extends CanvasLayer
## The show of a chest being opened: over a dark screen the closed chest shakes
## while the server answers, opens in a burst of light and the item rises from
## it, with what came along and the way to open another one.

## `button` is the one pressed, to stay off until the server answers.
signal again_pressed(button: Button)

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const ART := "res://world/town/chests_window/art/chest_%s.png"
const OPEN_SOUND := preload("res://audio/combat/heal_chime.ogg")
const LAYER := 30
const FRAME := Vector2(48, 48)
const FRAMES := 4
const CHEST_SCALE := 4.0
const STAGE := Vector2(300, 320)
const ITEM_SIDE := 88.0
## The least the chest shakes, however fast the server is.
const SHAKE_SECONDS := 0.7
const FRAME_SECONDS := 0.1
const RISE_SECONDS := 0.5
const SPARKS := {"common": 22, "uncommon": 28, "rare": 36, "epic": 48, "legendary": 70}

var _chest: TextureRect
var _art := AtlasTexture.new()
var _item: TextureRect
var _glow: TextureRect
var _sparks: CPUParticles2D
var _name: Label
var _details: Label
var _gold: Label
var _dust: Label
var _prize: VBoxContainer
var _again: Button
var _back: Button
var _sound := AudioStreamPlayer.new()
var _show: Tween
var _keys_left := 0
## The chest is opening; a tap skips to the end of it.
var _opening := false
var _shaking_since := 0


func _init(kind: String, title: String, color: Color) -> void:
	name = "ChestOpening"
	layer = LAYER
	_art.atlas = load(ART % kind) as Texture2D
	var backdrop := ModalBackdrop.new(queue_free)
	backdrop.color = Color(0.01, 0.01, 0.03, 0.94)
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(margin)
	# Upright the text goes under the chest; on a phone lying down, beside it.
	var halves := BoxContainer.new()
	halves.alignment = BoxContainer.ALIGNMENT_CENTER
	halves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halves.add_theme_constant_override("separation", 12)
	halves.resized.connect(func() -> void: halves.vertical = halves.size.y >= halves.size.x)
	margin.add_child(halves)
	halves.add_child(_build_stage())
	halves.add_child(_build_texts(title, color))
	_sound.stream = OPEN_SOUND
	_sound.bus = &"SFX"
	add_child(_sound)


func _ready() -> void:
	shake()


## Back to the closed chest, waiting for the server.
func shake() -> void:
	_restart_show()
	_show_frame(0)
	_item.modulate.a = 0.0
	_glow.modulate.a = 0.0
	_set_prize_visible(false)
	_shaking_since = Time.get_ticks_msec()
	_show.set_loops()
	for angle: float in [-3.0, 3.0, -2.0, 2.0, 0.0]:
		_show.tween_property(_chest, "rotation_degrees", angle, 0.06)
	_show.tween_interval(0.12)


## Opens the chest and shows what the server put in it ({item, quality, gold,
## dust}). `keys_left` is how many more of these chests can be opened.
func reveal(found: Dictionary, keys_left: int) -> void:
	_fill_prize(found, keys_left)
	var shaken := (Time.get_ticks_msec() - _shaking_since) / 1000.0
	if shaken < SHAKE_SECONDS:
		await get_tree().create_timer(SHAKE_SECONDS - shaken).timeout
		if not is_inside_tree():
			return
	_restart_show()
	_opening = true
	_chest.rotation_degrees = 0.0
	for frame in range(1, FRAMES):
		_show.tween_callback(_show_frame.bind(frame))
		if frame == 2:
			_show.tween_callback(_burst)
		_show.tween_interval(FRAME_SECONDS)
	var top := Vector2((STAGE.x - ITEM_SIDE) / 2.0, 4.0)
	_item.position = top + Vector2(0, 150)
	_item.scale = Vector2.ONE * 0.4
	_show.tween_property(_item, "modulate:a", 1.0, 0.15)
	_show.parallel().tween_property(_item, "position", top, RISE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.parallel().tween_property(_item, "scale", Vector2.ONE, RISE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.parallel().tween_property(_glow, "modulate:a", 1.0, RISE_SECONDS)
	_show.tween_callback(_set_prize_visible.bind(true))


## A tap in the middle of the show goes straight to the prize.
func skip() -> void:
	if _opening:
		_show.custom_step(FRAME_SECONDS * FRAMES + RISE_SECONDS)


func _build_stage() -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = STAGE
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var chest_size := FRAME * CHEST_SCALE
	_glow = _picture(_glow_texture(), Vector2.ONE * 240.0)
	_glow.position = Vector2((STAGE.x - 240.0) / 2.0, -70.0)
	stage.add_child(_glow)
	_chest = _picture(_art, chest_size)
	_chest.position = Vector2((STAGE.x - chest_size.x) / 2.0, STAGE.y - chest_size.y)
	_chest.pivot_offset = Vector2(chest_size.x / 2.0, chest_size.y)
	stage.add_child(_chest)
	_sparks = _build_sparks()
	_sparks.position = _chest.position + Vector2(chest_size.x / 2.0, chest_size.y * 0.5)
	stage.add_child(_sparks)
	_item = _picture(null, Vector2.ONE * ITEM_SIDE)
	_item.name = "ChestPrizeIcon"
	_item.pivot_offset = Vector2.ONE * ITEM_SIDE / 2.0
	stage.add_child(_item)
	return stage


func _build_texts(title: String, color: Color) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.custom_minimum_size.x = STAGE.x
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_line(title, 24, color))

	_prize = VBoxContainer.new()
	_prize.name = "ChestPrize"
	_prize.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prize.add_theme_constant_override("separation", 8)
	column.add_child(_prize)
	_name = _line("", 20, PixelUI.LIGHT_TEXT)
	_prize.add_child(_name)
	_details = _line("", 16, PixelUI.MUTED_TEXT)
	_prize.add_child(_details)
	var extras := HBoxContainer.new()
	extras.alignment = BoxContainer.ALIGNMENT_CENTER
	extras.add_theme_constant_override("separation", 12)
	_prize.add_child(extras)
	_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	extras.add_child(PixelUI.make_pill("gold", _gold))
	_dust = PixelUI.make_label("", 16, PixelUI.LIGHT_TEXT, false)
	extras.add_child(PixelUI.make_pill("dust", _dust))

	_again = PixelUI.make_button("", Vector2(0, 48), true)
	_again.name = "OpenAnother"
	_again.pressed.connect(func() -> void: again_pressed.emit(_again))
	_prize.add_child(_again)
	_back = PixelUI.make_button("Voltar", Vector2(0, 44))
	_back.name = "ChestBack"
	_back.pressed.connect(queue_free)
	_prize.add_child(_back)
	return column


## The sparks fly out and stop in a ring around the chest.
func _build_sparks() -> CPUParticles2D:
	var sparks := CPUParticles2D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.lifetime = 1.8
	sparks.spread = 180.0
	sparks.gravity = Vector2(0, 14)
	sparks.initial_velocity_min = 190.0
	sparks.initial_velocity_max = 330.0
	sparks.damping_min = 170.0
	sparks.damping_max = 230.0
	sparks.scale_amount_min = 3.0
	sparks.scale_amount_max = 6.0
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	sparks.color_ramp = fade
	return sparks


func _fill_prize(found: Dictionary, keys_left: int) -> void:
	var item_id := str(found.get("item", ""))
	var item: Dictionary = ItemDatabase.get_item(item_id)
	var rarity := ItemDatabase.rarity_of(ItemDatabase.quality_of(found))
	var color := ItemDatabase.rarity_color(rarity)
	_item.texture = ItemDatabase.icon(item_id)
	_glow.self_modulate = color
	_sparks.color = color.lightened(0.35)
	_sparks.amount = SPARKS[rarity]
	_name.text = str(item.get("name", item_id))
	_name.add_theme_color_override("font_color", color)
	_details.text = "%s, nível %d" % [ItemDatabase.rarity_name(rarity), int(item.get("level", 1))]
	_gold.text = "+%d" % int(found.get("gold", 0))
	_dust.text = "+%d" % int(found.get("dust", 0))
	_again.text = "Abrir outro (%d)" % keys_left if keys_left > 0 else "Sem mais chaves"
	_keys_left = keys_left


## The prize keeps its place while hidden, so the chest never jumps.
func _set_prize_visible(on: bool) -> void:
	_prize.modulate.a = 1.0 if on else 0.0
	_again.disabled = not on or _keys_left <= 0
	_back.disabled = not on
	_opening = false


func _burst() -> void:
	_sparks.restart()
	_sound.play()


func _show_frame(frame: int) -> void:
	_art.region = Rect2(Vector2(FRAME.x * frame, 0), FRAME)


func _restart_show() -> void:
	if _show != null:
		_show.kill()
	_show = create_tween()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()


static func _line(text: String, font_size: int, color: Color) -> Label:
	var label := PixelUI.make_label(text, font_size, color, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _picture(texture: Texture2D, side: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = side
	return picture


static func _glow_texture() -> GradientTexture2D:
	var light := Gradient.new()
	light.set_color(0, Color(1, 1, 1, 0.55))
	light.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = light
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture
