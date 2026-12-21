extends CanvasLayer
## The day's tasks. The server draws three per character each day, counts the
## hunts and pays the gems; this screen only shows them and asks to collect.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _list: VBoxContainer
var _status: Label
var _busy := false


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Tarefas do dia",
		_on_back,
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
	var api := get_node_or_null("/root/ApiClient")
	if api == null:
		_status.text = "As tarefas precisam do servidor."
		return
	var result: Dictionary = await api.daily_tasks()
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


func _make_task_card(task: Dictionary) -> Control:
	var progress := int(task.get("progress", 0))
	var target := maxi(1, int(task.get("target", 1)))
	var done := bool(task.get("done", progress >= target))
	var claimed := bool(task.get("claimed", false))
	var card := PixelUI.make_panel(
		Color("#22301A") if done else PixelUI.PEACH_CARD,
		Vector2(0, 0),
		Color("#8EE08A") if done else Color("#A8843E")
	)
	card.name = "Task_%s" % str(task.get("key", ""))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	var title_lbl := PixelUI.make_label(str(task.get("title", "")), 16, PixelUI.INK, false)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)

	var reward_lbl := PixelUI.make_label("+%d gemas" % int(task.get("rewardGems", 0)), 14, Color("#7FD6FF"), false)
	row.add_child(PixelUI.with_icon("gem", reward_lbl))

	v.add_child(PixelUI.make_label(str(task.get("description", "")), 13, PixelUI.MUTED_TEXT, false))

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 8)
	v.add_child(progress_row)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = float(target)
	bar.value = float(mini(progress, target))
	bar.show_percentage = false
	PixelUI.style_progress_bar(bar, PixelUI.GREEN if done else PixelUI.GOLD)
	progress_row.add_child(bar)

	var prog_lbl := PixelUI.make_label("%d/%d" % [mini(progress, target), target], 12,
		Color("#8EE08A") if done else PixelUI.INK, false)
	prog_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	progress_row.add_child(prog_lbl)

	if done:
		var claim := PixelUI.make_button("Recebido" if claimed else "Receber +%d gemas" % int(task.get("rewardGems", 0)),
			Vector2(0, 40), not claimed)
		claim.name = "ClaimButton"
		if not claimed:
			PixelUI.add_price_icon(claim, "gem")
		claim.disabled = claimed
		claim.pressed.connect(_on_claim.bind(str(task.get("key", "")), claim))
		v.add_child(claim)
	return card


func _on_claim(task_key: String, button: Button) -> void:
	if _busy:
		return
	var api := get_node_or_null("/root/ApiClient")
	if api == null:
		return
	_busy = true
	button.disabled = true
	var result: Dictionary = await api.claim_daily_task(task_key)
	_busy = false
	if not is_inside_tree():
		return
	if result.get("ok", false) and result.get("data") is Dictionary:
		button.text = "Recebido"
		button.icon = null
		PixelUI.show_toast(self, "+%d gemas" % int(result.data.get("gained", 0)), Color("#7FD6FF"))
	else:
		button.disabled = false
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


func _on_back() -> void:
	back_pressed.emit()
