extends CanvasLayer
## The bag: worn equipment on a paperdoll, a grid of bag slots and a detail
## card for whatever is selected, with Equipar / Usar / Desequipar. The worn
## equipment is in ui/scripts/inventory/paperdoll.gd.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT_SIZE := 56.0
const BAG_COLUMNS := 5
## From this panel width on, the detail card sits beside the bag.
const WIDE_LAYOUT := 700.0

var _subtitle: Label
var _layout: BoxContainer
var _detail_holder: VBoxContainer
var _paperdoll := Paperdoll.new(SLOT_SIZE)
var _bag_slots: Array[ItemSlot] = []
var _bag_label: Label

## {"kind": "bag" or "equip", "index": int, "slot": String}
var _selection := {}


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(self, "Mochila", back_pressed.emit, Vector2.INF, " ")
	_subtitle = shell["subtitle"]
	_layout = BoxContainer.new()
	_layout.vertical = true
	_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_theme_constant_override("separation", 10)
	shell["body"].add_child(_layout)
	_layout.add_child(_build_items())
	_detail_holder = VBoxContainer.new()
	_detail_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_holder.add_theme_constant_override("separation", 6)
	_layout.add_child(_detail_holder)

	PlayerInventory.changed.connect(_refresh)
	var panel: Control = shell["panel"]
	panel.resized.connect(_apply_layout.bind(panel))
	_apply_layout(panel)
	_refresh()


## Equipment on top, bag below, scrolling together.
func _build_items() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	column.add_child(PixelUI.make_label("Equipamento", 17, PixelUI.GOLD, false))
	_paperdoll.slot_pressed.connect(_select_equip)
	_paperdoll.item_dropped.connect(_on_drop)
	column.add_child(_paperdoll)
	_bag_label = PixelUI.make_label("Bolsa", 17, PixelUI.GOLD, false)
	column.add_child(_bag_label)
	column.add_child(_build_bag())
	return scroll


func _build_bag() -> CenterContainer:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = BAG_COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	center.add_child(grid)
	for i in PlayerInventory.BAG_SIZE:
		var slot := ItemSlot.new(SLOT_SIZE)
		slot.name = "BagSlot%d" % i
		slot.pressed.connect(_select_bag.bind(i))
		slot.drop_target = _on_drop.bind({"kind": "bag", "index": i})
		grid.add_child(slot)
		_bag_slots.append(slot)
	return center


func _apply_layout(panel: Control) -> void:
	var wide := panel.size.x >= WIDE_LAYOUT
	_layout.vertical = not wide
	_detail_holder.custom_minimum_size = Vector2(330 if wide else 0, 0)
	_detail_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL if wide else Control.SIZE_SHRINK_END


# ---------------------------------------------------------------- refresh
func _refresh() -> void:
	var bag: Array = PlayerInventory.bag
	_subtitle.text = "Espaços: %d / %d" % [bag.size(), PlayerInventory.BAG_SIZE]
	_bag_label.text = "Bolsa  (%d/%d)" % [bag.size(), PlayerInventory.BAG_SIZE]
	var selected_index := int(_selection["index"]) if _selection.get("kind") == "bag" else -1
	for i in _bag_slots.size():
		var slot := _bag_slots[i]
		var filled := i < bag.size()
		slot.set_item(bag[i]["id"] if filled else "", int(bag[i]["qty"]) if filled else 0)
		slot.drag_source = {"kind": "bag", "index": i} if filled else {}
		slot.selected = i == selected_index
	_paperdoll.refresh(str(_selection["slot"]) if _selection.get("kind") == "equip" else "")
	_refresh_detail()


func _refresh_detail() -> void:
	for child in _detail_holder.get_children():
		child.queue_free()
	var hint := "Toque em um item para ver os detalhes."
	match _selection.get("kind", ""):
		"bag":
			var index := int(_selection["index"])
			if index < PlayerInventory.bag.size():
				var entry: Dictionary = PlayerInventory.bag[index]
				_detail_holder.add_child(ItemCard.detail(entry["id"], int(entry["qty"]), _bag_actions(index)))
				return
			_selection = {}
		"equip":
			var slot_name := str(_selection["slot"])
			var worn := PlayerInventory.equipped(slot_name)
			if not worn.is_empty():
				var actions := [{"label": "Desequipar", "kind": "gold", "name": "UnequipButton", "callback": _unequip.bind(slot_name)}]
				_detail_holder.add_child(ItemCard.detail(worn, 1, actions, "Equipado em: %s" % ItemDatabase.SLOT_NAMES[slot_name]))
				return
			hint = "Nada equipado em %s." % ItemDatabase.SLOT_NAMES.get(slot_name, "")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style(true))
	card.add_child(PixelUI.make_label(hint, 14, PixelUI.MUTED_TEXT, true))
	_detail_holder.add_child(card)


## The buttons of the detail card for the item at this place of the bag.
func _bag_actions(index: int) -> Array:
	var item_id: String = PlayerInventory.bag[index]["id"]
	var actions := []
	if ItemDatabase.is_equipment(item_id):
		var worn := PlayerInventory.equipped(str(ItemDatabase.get_item(item_id)["slot"]))
		actions.append({"label": "Equipar" if worn.is_empty() else "Trocar", "kind": "green", "name": "EquipButton", "callback": _equip.bind(index)})
	elif ItemDatabase.is_usable(item_id):
		actions.append({"label": "Usar", "kind": "green", "name": "UseButton", "callback": _use.bind(index)})
	actions.append({"label": "Largar", "kind": "red", "name": "DropButton", "callback": _drop.bind(index)})
	return actions


# ---------------------------------------------------------------- actions
func _select_bag(index: int) -> void:
	if index >= PlayerInventory.bag.size():
		_selection = {}
	else:
		_selection = {"kind": "bag", "index": index}
	_refresh()


func _select_equip(slot_name: String) -> void:
	_selection = {"kind": "equip", "slot": slot_name}
	_refresh()


func _equip(index: int) -> void:
	var item_id: String = PlayerInventory.bag[index]["id"]
	var slot_name := str(ItemDatabase.get_item(item_id)["slot"])
	var error := PlayerInventory.equip_from_bag(index)
	if error.is_empty():
		_selection = {"kind": "equip", "slot": slot_name}
		PixelUI.show_toast(self, "Equipado: %s" % ItemDatabase.get_item(item_id)["name"], PixelUI.GREEN)
		_refresh()
	else:
		PixelUI.show_toast(self, error, PixelUI.RED)


func _unequip(slot_name: String) -> void:
	var error := PlayerInventory.unequip(slot_name)
	if error.is_empty():
		_selection = {"kind": "bag", "index": PlayerInventory.bag.size() - 1}
		_refresh()
	else:
		PixelUI.show_toast(self, error, PixelUI.RED)


func _use(index: int) -> void:
	var effect := PlayerInventory.use_at(index)
	if not effect.is_empty():
		PixelUI.show_toast(self, effect, PixelUI.GREEN)


func _drop(index: int) -> void:
	var item_name := str(ItemDatabase.get_item(PlayerInventory.bag[index]["id"])["name"])
	PlayerInventory.remove_at(index, int(PlayerInventory.bag[index]["qty"]))
	_selection = {}
	_refresh()
	PixelUI.show_toast(self, "Largou: %s" % item_name, PixelUI.MUTED_TEXT)


## Drag and drop between bag slots and the character's equipment.
func _on_drop(source: Dictionary, target: Dictionary) -> void:
	var from_kind := str(source.get("kind", ""))
	var to_kind := str(target.get("kind", ""))
	if from_kind == "bag" and to_kind == "bag":
		var to := mini(int(target["index"]), PlayerInventory.bag.size() - 1)
		PlayerInventory.move_in_bag(int(source["index"]), to)
		_selection = {"kind": "bag", "index": to}
		_refresh()
	elif from_kind == "bag" and to_kind == "equip":
		var index := int(source["index"])
		if index >= PlayerInventory.bag.size():
			return
		var item_slot := str(ItemDatabase.get_item(str(PlayerInventory.bag[index]["id"])).get("slot", ""))
		if item_slot != str(target["slot"]):
			PixelUI.show_toast(self, "Esse item não vai em %s." % ItemDatabase.SLOT_NAMES.get(str(target["slot"]), ""), PixelUI.RED)
			return
		_equip(index)
	elif from_kind == "equip" and to_kind == "bag":
		_unequip(str(source["slot"]))

