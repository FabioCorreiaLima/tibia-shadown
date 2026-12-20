class_name DailyTasksResponse
extends RefCounted
## Dados de GET /players/:id/daily-tasks.
## Use com result.data; o envelope (ok, code, error) continua no Dictionary.

var tasks: Array[DailyTask] = []
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> DailyTasksResponse:
	var resp := DailyTasksResponse.new()
	resp.raw = data
	var tasks_data: Variant = data.get("tasks", [])
	if tasks_data is Array:
		for entry in tasks_data:
			if entry is Dictionary:
				resp.tasks.append(DailyTask.from_dict(entry))
	return resp

func get_pending() -> Array[DailyTask]:
	var pending: Array[DailyTask] = []
	for task in tasks:
		if task.completed and not task.claimed:
			pending.append(task)
	return pending
