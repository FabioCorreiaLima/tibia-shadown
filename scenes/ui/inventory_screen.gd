extends CanvasLayer
## The bag: worn equipment on a paperdoll, a grid of bag slots and a detail
## card for whatever is selected, with Equipar / Usar / Desequipar.

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")
const SLOT_SIZE := 56.0
const WIDE_LAYOUT := 700.0

var _subtitle: Label
var _layout: BoxContainer
var _left_scroll: ScrollContainer
var _detail_holder: VBoxContainer
var _equip_slots := {}
var _bag_grid: GridContainer
var _bag_slots: Array = []
var _bag_label: Label
var _totals_labels := {}

## {"kind": "bag" or "equip", "index": int, "slot": String}
var _selection := {}


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(self, "Mochila", _on_back, Vector2(900.0, 940.0), " ")
	_subtitle = shell["subtitle"]
	var body: VBoxContainer = shell["body"]

	_layout = BoxContainer.new()
	_layout.vertical = true
	_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_theme_constant_override("separation", 10)
	body.add_child(_layout)

	_left_scroll = ScrollContainer.new()
	_left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_layout.add_child(_left_scroll)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	_left_scroll.add_child(left)

	left.add_child(_section_title("Equipamento"))
	left.add_child(_build_equipment())

	_bag_label = _section_title("Bolsa")
	left.add_child(_bag_label)
	var bag_center := CenterContainer.new()
	bag_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(bag_center)
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 5
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	bag_center.add_child(_bag_grid)
	for i in PlayerInventory.BAG_SIZE:
		var slot := ItemSlot.new(SLOT_SIZE)
		slot.name = "BagSlot%d" % i
		slot.pressed.connect(_select_bag.bind(i))
		_bag_grid.add_child(slot)
		_bag_slots.append(slot)

	_detail_holder = VBoxContainer.new()
	_detail_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_holder.add_theme_constant_override("separation", 6)
	_layout.add_child(_detail_holder)

	PlayerInventory.changed.connect(_refresh)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_refresh):
			PlayerInventory.changed.disconnect(_refresh)
	)
	var panel: Control = shell["panel"]
	panel.resized.connect(_apply_layout.bind(panel))
	_apply_layout(panel)
	_refresh()


func _section_title(text_value: String) -> Label:
	var lbl := PixelUI.make_label(text_value, 17, PixelUI.GOLD, false)
	return lbl


func _build_equipment() -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FantasySkin.card_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)

	# classic paperdoll: 3 columns, the body column in the middle
	var doll := GridContainer.new()
	doll.columns = 3
	doll.add_theme_constant_override("h_separation", 6)
	doll.add_theme_constant_override("v_separation", 6)
	row.add_child(doll)
	var layout := ["amulet", "head", "backpack", "weapon", "body", "shield", "ring", "legs", "ammo", "", "boots", ""]
	for slot_name in layout:
		if slot_name == "":
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
			doll.add_child(spacer)
			continue
		var slot := ItemSlot.new(SLOT_SIZE)
		slot.name = "Equip_%s" % slot_name
		slot.pressed.connect(_select_equip.bind(slot_name))
		slot.drop_target = _on_drop.bind({"kind": "equip", "slot": slot_name})
		doll.add_child(slot)
		_equip_slots[slot_name] = slot

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stats.custom_minimum_size = Vector2(120, 0)
	row.add_child(stats)
	for pair in [["attack", "Ataque", Color("#FF8A7A")], ["defense", "Defesa", Color("#E9C46A")], ["armor", "Armadura", Color("#8FD3F0")], ["gold", "Ouro", PixelUI.GOLD]]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.add_child(PixelUI.make_label(pair[1], 12, PixelUI.MUTED_TEXT, false))
		var value := PixelUI.make_label("0", 18, pair[2], false)
		box.add_child(value)
		stats.add_child(box)
		_totals_labels[pair[0]] = value
	return card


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
	for i in _bag_slots.size():
		var slot: ItemSlot = _bag_slots[i]
		if i < bag.size():
			slot.set_item(bag[i]["id"], int(bag[i]["qty"]))
			slot.drag_source = {"kind": "bag", "index": i}
		else:
			slot.set_item("", 0)
			slot.drag_source = {}
		slot.drop_target = _on_drop.bind({"kind": "bag", "index": i})
		slot.selected = _selection.get("kind", "") == "bag" and int(_selection.get("index", -1)) == i
	for slot_name in _equip_slots:
		var slot: ItemSlot = _equip_slots[slot_name]
		var worn := PlayerInventory.equipped(slot_name)
		slot.set_item(worn, PlayerInventory.ammo_count if slot_name == "ammo" else 1, slot_name)
		slot.drag_source = {} if worn.is_empty() else {"kind": "equip", "slot": slot_name}
		slot.selected = _selection.get("kind", "") == "equip" and _selection.get("slot", "") == slot_name
	var totals := PlayerInventory.totals()
	for key in ["attack", "defense", "armor"]:
		_totals_labels[key].text = str(totals[key])
	_totals_labels["gold"].text = str(PlayerInventory.gold())
	_refresh_detail()


func _refresh_detail() -> void:
	for child in _detail_holder.get_children():
		child.queue_free()
	var kind := str(_selection.get("kind", ""))
	if kind == "bag":
		var index := int(_selection["index"])
		if index >= PlayerInventory.bag.size():
			_selection = {}
		else:
			var entry: Dictionary = PlayerInventory.bag[index]
			var item_id: String = entry["id"]
			var actions := []
			if ItemDatabase.is_equipment(item_id):
				var slot := str(ItemDatabase.get_item(item_id)["slot"])
				var label := "Trocar" if not PlayerInventory.equipped(slot).is_empty() else "Equipar"
				actions.append({"label": label, "kind": "green", "name": "EquipButton", "callback": _equip.bind(index)})
			elif ItemDatabase.is_usable(item_id):
				actions.append({"label": "Usar", "kind": "green", "name": "UseButton", "callback": _use.bind(index)})
			actions.append({"label": "Largar", "kind": "red", "name": "DropButton", "callback": _drop.bind(index)})
			_detail_holder.add_child(ItemCard.detail(item_id, int(entry["qty"]), actions))
			return
	elif kind == "equip":
		var slot_name := str(_selection["slot"])
		var worn := PlayerInventory.equipped(slot_name)
		if not worn.is_empty():
			var actions := [{"label": "Desequipar", "kind": "gold", "name": "UnequipButton", "callback": _unequip.bind(slot_name)}]
			_detail_holder.add_child(ItemCard.detail(worn, 1, actions, "Equipado em: %s" % ItemDatabase.SLOT_NAMES[slot_name]))
			return
	var hint := PanelContainer.new()
	hint.add_theme_stylebox_override("panel", FantasySkin.card_style(true))
	var text := "Toque em um item para ver os detalhes."
	if kind == "equip":
		text = "Nada equipado em %s." % ItemDatabase.SLOT_NAMES.get(str(_selection.get("slot", "")), "")
	hint.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))
	_detail_holder.add_child(hint)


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
		var from := int(source["index"])
		PlayerInventory.move_in_bag(from, mini(int(target["index"]), PlayerInventory.bag.size() - 1))
		_selection = {"kind": "bag", "index": mini(int(target["index"]), PlayerInventory.bag.size() - 1)}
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


func _on_back() -> void:
	back_pressed.emit()
