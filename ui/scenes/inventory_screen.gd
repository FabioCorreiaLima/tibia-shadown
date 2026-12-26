extends CanvasLayer
## The bag: worn equipment on a paperdoll, a grid of bag slots and a detail
## card for whatever is selected, with Equipar / Usar / Desequipar. The worn
## equipment is in ui/scripts/inventory/paperdoll.gd.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT_SIZE := 56.0
const BAG_COLUMNS := 5
const LOCKED_NOTE := "Travado: não pode ser largado, desmanchado, vendido nem gasto."

var _subtitle: Label
var _detail_holder: Container
var _paperdoll := Paperdoll.new(SLOT_SIZE)
var _bag_slots: Array[ItemSlot] = []
var _bag_label: Label

## {"kind": "bag" or "equip", "index": int, "slot": String}
var _selection := {}
var _refresh_queued := false
## True while the server dismantles an item, so two taps don't ask twice.
var _busy := false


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
	_subtitle.text = "Espaços: %d / %d   •   Pó: %d" % [bag.size(), PlayerInventory.BAG_SIZE, ApiClient.forge.dust]
	_bag_label.text = "Bolsa  (%d/%d)" % [bag.size(), PlayerInventory.BAG_SIZE]
	var selected_index := int(_selection["index"]) if _selection.get("kind") == "bag" else -1
	for i in _bag_slots.size():
		var slot := _bag_slots[i]
		var filled := i < bag.size()
		slot.set_item(bag[i]["id"] if filled else "", int(bag[i]["qty"]) if filled else 0, "", ItemQuality.of(bag[i]) if filled else {})
		slot.drag_source = {"kind": "bag", "index": i} if filled else {}
		slot.selected = i == selected_index
		slot.show_own_copy()
		slot.locked = filled and PlayerInventory.is_locked(bag[i])
	_paperdoll.refresh(str(_selection["slot"]) if _selection.get("kind") == "equip" else "")
	_refresh_detail()


func _refresh_detail() -> void:
	PixelUI.clear(_detail_holder)
	var hint := "Toque em um item para ver os detalhes. Toque de novo para fechar."
	match _selection.get("kind", ""):
		"bag":
			var index := int(_selection["index"])
			if index < PlayerInventory.bag.size():
				var entry: Dictionary = PlayerInventory.bag[index]
				_detail_holder.add_child(ItemCard.detail(entry["id"], int(entry["qty"]), _bag_actions(index), LOCKED_NOTE if PlayerInventory.is_locked(entry) else "", ItemQuality.of(entry)))
				return
			_selection = {}
		"equip":
			var slot_name := str(_selection["slot"])
			var worn := PlayerInventory.equipped(slot_name)
			if not worn.is_empty():
				var locked: bool = PlayerInventory.equipment_locked.has(slot_name)
				var actions := [
					{"label": "Desequipar", "kind": "gold", "name": "UnequipButton", "callback": _unequip.bind(slot_name)},
					_lock_action(locked, PlayerInventory.lock_worn.bind(slot_name, not locked)),
				]
				_detail_holder.add_child(ItemCard.detail(worn, 1, actions, "Equipado em: %s" % ItemDatabase.SLOT_NAMES[slot_name], PlayerInventory.equipped_quality(slot_name)))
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
	var entry: Dictionary = PlayerInventory.bag[index]
	var locked := PlayerInventory.is_locked(entry)
	actions.append(_lock_action(locked, PlayerInventory.lock_bag.bind(index, not locked)))
	if ItemDatabase.dust(item_id) > 0:
		actions.append({"label": "Desmanchar", "kind": "red", "name": "DismantleButton", "callback": _ask_dismantle.bind(index), "disabled": locked or _busy})
	actions.append({"label": "Largar", "kind": "red", "name": "DropButton", "callback": _ask_drop.bind(index), "disabled": locked})
	return actions


func _lock_action(locked: bool, action: Callable) -> Dictionary:
	return {"label": "Destravar" if locked else "Travar", "kind": "navy", "name": "LockButton", "callback": action}


# ---------------------------------------------------------------- actions
func _select_bag(index: int) -> void:
	_toggle({"kind": "bag", "index": index} if index < PlayerInventory.bag.size() else {})


func _select_equip(slot_name: String) -> void:
	_toggle({"kind": "equip", "slot": slot_name})


## A tap shows the item; another tap on the same one closes it.
func _toggle(picked: Dictionary) -> void:
	_selection = {} if picked == _selection else picked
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
	var problem := ApiClient.stamina.potion_problem() if item_id == ItemDatabase.STAMINA_POTION else ""
	if not problem.is_empty():
		Toasts.say(self, problem, PixelUI.ERROR_TEXT)
		return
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


func _ask_dismantle(index: int) -> void:
	var entry: Dictionary = PlayerInventory.bag[index]
	var item_id := str(entry["id"])
	var qty := int(entry["qty"])
	var item_name := str(ItemDatabase.get_item(item_id)["name"])
	var what := item_name if qty == 1 else "%d %s" % [qty, item_name]
	ConfirmDialog.ask(self, "Desmanchar item", "Desmanchar %s? O item some para sempre e vira %d de pó para a forja." % [what, ItemDatabase.dust(item_id) * qty],
		"Desmanchar", _dismantle.bind(index, item_id))


func _dismantle(index: int, item_id: String) -> void:
	# The bag may have changed while the question was open.
	if _busy or index >= PlayerInventory.bag.size() or PlayerInventory.bag[index]["id"] != item_id:
		return
	_busy = true
	var result: Dictionary = await PlayerInventory.dismantle_at(index)
	_busy = false
	if not is_inside_tree():
		return
	if str(result["error"]).is_empty():
		_selection = {}
		Toasts.say(self, "Você ganhou %d de pó." % int(result["gained"]), PixelUI.GREEN)
	else:
		Toasts.say(self, str(result["error"]), PixelUI.ERROR_TEXT)
	_refresh()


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

