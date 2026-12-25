class_name Paperdoll
extends PanelContainer
## The worn equipment, laid out like a body, with its totals beside it.

signal slot_pressed(slot_name: String)
## Something was dragged onto a slot (see ItemSlot.drag_source).
signal item_dropped(source: Dictionary, target: Dictionary)

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## Three columns, the body in the middle one; "" is an empty place.
const PLACES := ["amulet", "head", "backpack", "weapon", "body", "shield", "ring", "legs", "ammo", "trinket", "boots", ""]
const TOTALS := [
	["attack", "Ataque", Color("#FF8A7A")], ["defense", "Defesa", Color("#E9C46A")],
	["armor", "Armadura", Color("#8FD3F0")], ["gold", "Ouro", PixelUI.GOLD],
]

var _slots := {}
var _totals := {}


func _init(slot_size: float) -> void:
	add_theme_stylebox_override("panel", FantasySkin.card_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.add_child(_build_slots(slot_size))
	row.add_child(_build_totals())


func refresh(selected_slot: String) -> void:
	for slot_name: String in _slots:
		var slot: ItemSlot = _slots[slot_name]
		var worn := PlayerInventory.equipped(slot_name)
		slot.set_item(worn, PlayerInventory.ammo_count if slot_name == "ammo" else 1, slot_name, PlayerInventory.equipped_quality(slot_name))
		slot.drag_source = {} if worn.is_empty() else {"kind": "equip", "slot": slot_name}
		slot.selected = slot_name == selected_slot
		slot.show_own_copy()
		slot.locked = PlayerInventory.equipment_locked.has(slot_name)
	var totals := PlayerInventory.gear.totals()
	for key in ["attack", "defense", "armor"]:
		_totals[key].text = str(totals[key])
	_totals["gold"].text = str(PlayerInventory.gold())


func _build_slots(slot_size: float) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for slot_name: String in PLACES:
		if slot_name.is_empty():
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(slot_size, slot_size)
			grid.add_child(spacer)
			continue
		var slot := ItemSlot.new(slot_size)
		slot.name = "Equip_%s" % slot_name
		slot.pressed.connect(slot_pressed.emit.bind(slot_name))
		slot.drop_target = item_dropped.emit.bind({"kind": "equip", "slot": slot_name})
		grid.add_child(slot)
		_slots[slot_name] = slot
	return grid


func _build_totals() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.custom_minimum_size = Vector2(120, 0)
	for total in TOTALS:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.add_child(PixelUI.make_label(total[1], 12, PixelUI.MUTED_TEXT, false))
		var value := PixelUI.make_label("0", 18, total[2], false)
		box.add_child(value)
		column.add_child(box)
		_totals[total[0]] = value
	return column
