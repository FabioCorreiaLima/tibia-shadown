class_name TaskCard
extends VBoxContainer
## One of the day's tasks: what to do, how far it is and what it pays. When
## it is done, a button asks for the gems.

signal claim_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const DONE_COLOR := Color("#8EE08A")
const GEMS_COLOR := Color("#7FD6FF")

## The picture of each kind of task, by the start of its key.
const PICTURES := {"hunt": "bosses", "clear": "ranking", "runs": "speed"}

var _claim: Button


## task: as the server sends it (see missions_screen.gd).
func _init(task: Dictionary) -> void:
	add_theme_constant_override("separation", 6)
	var target := maxi(1, int(task.get("target", 1)))
	var progress := mini(int(task.get("progress", 0)), target)
	var done := is_done(task)
	var gems := int(task.get("rewardGems", 0))

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	add_child(header)
	var kind := str(task.get("key", "")).get_slice("_", 0)
	header.add_child(PixelUI.make_icon(ArtIcons.texture(PICTURES.get(kind, "tasks")), 40.0))
	var title := PixelUI.make_label(str(task.get("title", "")), 16, PixelUI.INK, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(PixelUI.with_icon("gem", PixelUI.make_label("+" + PixelUI.count_text(gems, "gema", "gemas"), 14, GEMS_COLOR, false)))
	add_child(PixelUI.make_label(str(task.get("description", "")), 13, PixelUI.MUTED_TEXT, false))
	add_child(_build_progress(progress, target, done))
	if done:
		_build_claim(gems, bool(task.get("claimed", false)))


static func is_done(task: Dictionary) -> bool:
	return bool(task.get("done", int(task.get("progress", 0)) >= maxi(1, int(task.get("target", 1)))))


## While the server answers, or for good once it paid.
func lock() -> void:
	_claim.disabled = true


func unlock() -> void:
	_claim.disabled = false


func show_claimed() -> void:
	_claim.disabled = true
	_claim.text = "Recebido"
	_claim.icon = null


func _build_progress(progress: int, target: int, done: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = target
	bar.value = progress
	bar.show_percentage = false
	PixelUI.style_progress_bar(bar, PixelUI.GREEN if done else PixelUI.GOLD)
	row.add_child(bar)
	var count := PixelUI.make_label("%d/%d" % [progress, target], 12, DONE_COLOR if done else PixelUI.INK, false)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(count)
	return row


func _build_claim(gems: int, claimed: bool) -> void:
	_claim = PixelUI.make_button("Receber " + PixelUI.count_text(gems, "gema", "gemas"), Vector2(0, 40), not claimed)
	_claim.name = "ClaimButton"
	_claim.pressed.connect(claim_pressed.emit)
	if claimed:
		show_claimed()
	else:
		PixelUI.add_price_icon(_claim, "gem")
	add_child(_claim)
