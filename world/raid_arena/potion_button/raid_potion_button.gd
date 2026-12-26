class_name RaidPotionButton
extends Button
## Drinks a healing potion of the bag in the fight against the invasion's boss,
## the weakest one first. The bag's count is the server's.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## Potion -> share of the character's whole life it gives back. The weakest first.
const HEALS := {"potion_health": 0.4, "potion_strong_health": 0.8}
const COOLDOWN_SECONDS := 10.0
const SIDE := 76.0

var _health: HealthComponent
var _wait := 0.0
var _icon: TextureRect
var _text: Label


func _init(health: HealthComponent) -> void:
	_health = health
	name = "PotionButton"
	tooltip_text = "Beber poção de vida"
	custom_minimum_size = Vector2(SIDE, SIDE)
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_END
	PixelUI.skin_button(self, "navy")
	_icon = PixelUI.make_icon(null, SIDE - 24.0)
	_icon.position = Vector2(12, 8)
	add_child(_icon)
	_text = HudParts.centered_over(self, HudParts.outlined_label(18, Color.WHITE))
	_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pressed.connect(drink)
	PlayerInventory.changed.connect(_refresh)
	_health.health_changed.connect(_refresh)


func _ready() -> void:
	_refresh()


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait = maxf(_wait - delta, 0.0)
		_refresh()


func drink() -> void:
	var index := _place()
	if disabled or index < 0:
		return
	var share: float = HEALS[PlayerInventory.bag[index]["id"]]
	_wait = COOLDOWN_SECONDS
	_health.heal(_health.max_health * share)
	PlayerInventory.use_at(index)


## Where the next potion is in the bag; -1 when there is none.
static func _place() -> int:
	for potion: String in HEALS:
		for index in PlayerInventory.bag.size():
			if PlayerInventory.bag[index]["id"] == potion:
				return index
	return -1


func _refresh() -> void:
	var index := _place()
	visible = index >= 0
	if index < 0:
		return
	var potion: String = PlayerInventory.bag[index]["id"]
	_icon.texture = ItemIcons.of(potion)
	_text.text = "%ds" % ceili(_wait) if _wait > 0.0 else str(PlayerInventory.count_of(potion))
	disabled = _wait > 0.0 or _health.current_health <= 0.0 or _health.current_health >= _health.max_health
