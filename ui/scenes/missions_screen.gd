extends CanvasLayer
## The day's tasks. The server draws three per character each day, counts the
## hunts and pays the gems; this screen only shows them and asks to collect.
## Each task's card is in ui/scripts/missions/task_card.gd.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _list: VBoxContainer
var _status: Label
var _busy := false


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Tarefas do dia",
		back_pressed.emit,
		Vector2.INF,
		"Três tarefas novas todo dia, pagas em gemas"
	)
	var body: VBoxContainer = shell["body"]

	_status = PixelUI.make_label("Carregando as tarefas...", 13, PixelUI.MUTED_TEXT, false)
	body.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_load()


func _load() -> void:
	var result: Dictionary = await ApiClient.daily_tasks()
	if not is_inside_tree():
		return
	if not result.get("ok", false) or not (result.get("data") is Dictionary):
		_status.text = str(result.get("error", "Não foi possível carregar as tarefas."))
		return
	show_tasks(result.data)


## Draws the server's answer; public so tests can feed it directly.
func show_tasks(data: Dictionary) -> void:
	for child in _list.get_children():
		child.queue_free()
	var tasks: Array = data.get("tasks", [])
	_status.text = "Novas tarefas %s." % _reset_text(str(data.get("resetsAt", ""))) if not tasks.is_empty() \
		else "Nenhuma tarefa para hoje."
	for task in tasks:
		if task is Dictionary:
			_list.add_child(_make_task_card(task))


func _make_task_card(task: Dictionary) -> PanelContainer:
	var done := TaskCard.is_done(task)
	var panel := PixelUI.make_panel(Color("#22301A") if done else PixelUI.PEACH_CARD, Vector2.ZERO, TaskCard.DONE_COLOR if done else Color("#A8843E"))
	panel.name = "Task_%s" % str(task.get("key", ""))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := TaskCard.new(task)
	card.claim_pressed.connect(_claim.bind(str(task.get("key", "")), card))
	panel.add_child(card)
	return panel


func _claim(task_key: String, card: TaskCard) -> void:
	if _busy:
		return
	_busy = true
	card.lock()
	var result: Dictionary = await ApiClient.claim_daily_task(task_key)
	_busy = false
	if not is_inside_tree():
		return
	if result.get("ok", false) and result.get("data") is Dictionary:
		card.show_claimed()
		PixelUI.show_toast(self, "+%d gemas" % int(result.data.get("gained", 0)), TaskCard.GEMS_COLOR)
	else:
		card.unlock()
		PixelUI.show_toast(self, str(result.get("error", "Não foi possível receber agora.")))


## "em 5 h" or "em 20 min" until the server's reset time.
func _reset_text(iso: String) -> String:
	if iso.is_empty():
		return "amanhã"
	var reset := Time.get_unix_time_from_datetime_string(iso.substr(0, 19))
	var left := int(reset - Time.get_unix_time_from_system())
	if left <= 0:
		return "agora"
	if left >= 3600:
		return "em %d h" % int(ceil(left / 3600.0))
	return "em %d min" % maxi(1, int(ceil(left / 60.0)))

