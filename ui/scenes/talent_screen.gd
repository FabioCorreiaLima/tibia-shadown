extends CanvasLayer
## The talent tree of the character: pick a talent to read about it in the
## card below and take it with the points each level gives. The card and the
## list of spells are in ui/scripts/talents/.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const TreeView = preload("res://ui/scenes/talent_tree_view.gd")
## Two columns of spells only when the window has room for them.
const TWO_COLUMN_MIN_WIDTH := 660.0

var _spent_talents: Array = []
var _level := 1
var _selected := ""
var _points_label: Label
var _tree: TreeView
var _detail := TalentDetail.new()
var _spells := VocationSpellList.new()


func _ready() -> void:
	_build()
	_load_talents()
	_select(_first_open())
	get_viewport().size_changed.connect(_update_columns)
	_update_columns()


func _build() -> void:
	var shell := PixelUI.create_modal_shell(self, "Árvore de Talentos", back_pressed.emit, Vector2.INF, "Pontos disponíveis: 0")
	_points_label = shell["subtitle"]
	var body: VBoxContainer = shell["body"]
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	content.add_child(PixelUI.make_label("Cada talento precisa do talento acima dele.", 12, PixelUI.MUTED_TEXT, false))
	_tree = TreeView.new()
	_tree.name = "TalentTreeView"
	_tree.node_selected.connect(_select)
	content.add_child(_tree)
	content.add_child(PixelUI.make_label("Magias da Vocação", 17, PixelUI.INK, false))
	content.add_child(_spells)
	if ClassManager.current_vocation_data != null:
		_spells.fill(ClassManager.current_vocation_data, SaveManager.get_class_stat(ClassManager.current_class.id, "unlocked_spells", []))

	var card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2.ZERO, Color("#A8843E"))
	card.name = "TalentDetail"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(_detail)
	_detail.acquire_pressed.connect(_acquire_selected)
	body.add_child(card)


func _update_columns() -> void:
	_spells.columns = 2 if get_viewport().get_visible_rect().size.x >= TWO_COLUMN_MIN_WIDTH else 1


## The first talent that can be taken now, or the first of the tree.
func _first_open() -> String:
	var talents := TalentTree.nodes()
	for talent in talents:
		if _block_reason(str(talent["id"])).is_empty():
			return str(talent["id"])
	return "" if talents.is_empty() else str(talents[0]["id"])


func _block_reason(talent_id: String) -> String:
	return TalentTree.block_reason(talent_id, _spent_talents, _level)


func _select(talent_id: String) -> void:
	_selected = talent_id
	var free := maxi(0, TalentTree.points_for_level(_level) - TalentTree.spent_points(_spent_talents))
	_points_label.text = "Pontos disponíveis: %d" % free
	_tree.refresh(_spent_talents, _level, _selected)
	var talent := TalentTree.get_node_def(_selected)
	if not talent.is_empty():
		_detail.show_talent(talent, _block_reason(_selected))


func _acquire_selected() -> void:
	if not _block_reason(_selected).is_empty():
		return
	_spent_talents.append(_selected)
	SaveManager.set_class_stat(ClassManager.current_class.id, "spent_talents", _spent_talents.duplicate())
	PixelUI.show_toast(self, "Talento adquirido: %s" % str(TalentTree.get_node_def(_selected)["title"]), PixelUI.GREEN)
	_select(_first_open())


## The saved talents, without the ones the level or the tree doesn't allow.
func _load_talents() -> void:
	var class_id: String = ClassManager.current_class.id
	_level = int(SaveManager.get_class_stat(class_id, "level", 1))
	var saved: Variant = SaveManager.get_class_stat(class_id, "spent_talents", [])
	_spent_talents = TalentTree.sanitize(saved if saved is Array else [], _level)
	if not saved is Array or _spent_talents != saved:
		SaveManager.set_class_stat(class_id, "spent_talents", _spent_talents.duplicate())
