class_name DailyTasksResponse
extends RefCounted
## Resposta de GET /players/:id/daily-tasks.

var tasks: Array[DailyTask]
var raw: Dictionary

func _init() -> void:
	tasks = []
	raw = {}

static func from_dict(data: Dictionary) -> DailyTasksResponse:
	var resp := DailyTasksResponse.new()
	resp.raw = data
	var tasks_data := data.get("tasks", data.get("daily_tasks", []))
	if tasks_data is Array:
		resp.tasks = tasks_data.map(func(t: Dictionary): DailyTask:
			return DailyTask.from_dict(t)
		)
	return resp

func get_pending() -> Array[DailyTask]:
	var pending: Array[DailyTask] = []
	for t in tasks:
		if t.completed and not t.claimed:
			pending.append(t)
	return pending

func get_completed_unclaimed() -> Array[DailyTask]:
	return get_pending()