extends CanvasLayer
## The bag: worn equipment on a paperdoll, a grid of bag slots and a detail
## card for whatever is selected, with Equipar / Usar / Desequipar. The worn
## equipment is in ui/scripts/inventory/paperdoll.gd.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT_SIZE := 56.0
const BAG_COLUMNS := 5

var _subtitle: Label
var _detail_holder: Container
var _paperdoll := Paperdoll.new(SLOT_SIZE)
var _bag_slots: Array[ItemSlot] = []
var _bag_label: Label

## {"kind": "bag" or "equip", "index": int, "slot": String}
var _selection := {}
var _refresh_queued := false


func _ready() -> void:
	var shell := ModalShell.build(self, "Mochila", back_pressed.emit, Vector2.INF, " ")
	_subtitle = shell["subtitle"]
	var layout := ListAndDetail.new(_build_items())
	_detail_holder = layout.detail
	shell["body"].add_child(layout)

	PlayerInventory.changed.connect(_refresh_soon)
	_refresh()


## Equipment on top, bag below, scrolling together.
func _build_items() -> TouchScroll:
	var scroll := TouchScroll.new(10)
	var column := scroll.content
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


# ---------------------------------------------------------------- refresh
## One action may change the bag more than once; the screen is drawn once.
func _refresh_soon() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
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
	PixelUI.clear(_detail_holder)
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
	_detail_holder.add_child(ItemCard.hint(hint))


## The buttons of the detail card for the item at this place of the bag.
func _bag_actions(index: int) -> Array:
	var item_id: String = PlayerInventory.bag[index]["id"]
	var actions := []
	if ItemDatabase.is_equipment(item_id):
		var worn := PlayerInventory.equipped(str(ItemDatabase.get_item(item_id)["slot"]))
		actions.append({"label": "Equipar" if worn.is_empty() else "Trocar", "kind": "green", "name": "EquipButton", "callback": _equip.bind(index)})
	elif ItemDatabase.is_usable(item_id):
		actions.append({"label": "Usar", "kind": "green", "name": "UseButton", "callback": _use.bind(index)})
	actions.append({"label": "Largar", "kind": "red", "name": "DropButton", "callback": _ask_drop.bind(index)})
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
		Toasts.say(self, "Equipado: %s" % ItemDatabase.get_item(item_id)["name"], PixelUI.GREEN)
		_refresh()
	else:
		Toasts.say(self, error, PixelUI.ERROR_TEXT)


func _unequip(slot_name: String) -> void:
	var error := PlayerInventory.unequip(slot_name)
	if error.is_empty():
		_selection = {"kind": "bag", "index": PlayerInventory.bag.size() - 1}
		_refresh()
	else:
		Toasts.say(self, error, PixelUI.ERROR_TEXT)


func _use(index: int) -> void:
	var item_id: String = PlayerInventory.bag[index]["id"]
	var effect := PlayerInventory.use_at(index)
	# The last of the stack is gone: don't leave "Usar" over the next item.
	if index >= PlayerInventory.bag.size() or PlayerInventory.bag[index]["id"] != item_id:
		_selection = {}
		_refresh()
	if not effect.is_empty():
		Toasts.say(self, effect, PixelUI.GREEN)


func _ask_drop(index: int) -> void:
	var entry: Dictionary = PlayerInventory.bag[index]
	var what := str(ItemDatabase.get_item(entry["id"])["name"])
	if int(entry["qty"]) > 1:
		what = "%d %s" % [int(entry["qty"]), what]
	ConfirmDialog.ask(self, "Largar item", "Largar %s? O item some para sempre." % what, "Largar", _drop.bind(index, str(entry["id"])))


func _drop(index: int, item_id: String) -> void:
	# The bag may have changed while the question was open.
	if index >= PlayerInventory.bag.size() or PlayerInventory.bag[index]["id"] != item_id:
		return
	var item_name := str(ItemDatabase.get_item(item_id)["name"])
	PlayerInventory.remove_at(index, int(PlayerInventory.bag[index]["qty"]))
	_selection = {}
	_refresh()
	Toasts.say(self, "Largou: %s" % item_name, PixelUI.MUTED_TEXT)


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
			Toasts.say(self, "Esse item não vai em %s." % ItemDatabase.SLOT_NAMES.get(str(target["slot"]), ""), PixelUI.ERROR_TEXT)
			return
		_equip(index)
	elif from_kind == "equip" and to_kind == "bag":
		_unequip(str(source["slot"]))

