class_name DailyTask
extends RefCounted
## Uma tarefa diária do personagem, retornada por GET /players/:id/daily-tasks.

var task_key: String
var title: String
var description: String
var reward_gems: int
var completed: bool
var claimed: bool

func _init() -> void:
	pass

static func from_dict(data: Dictionary) -> DailyTask:
	var task := DailyTask.new()
	task.task_key = str(data.get("task_key", data.get("key", "")))
	task.title = str(data.get("title", ""))
	task.description = str(data.get("description", ""))
	task.reward_gems = int(data.get("reward_gems", data.get("reward", 0)))
	task.completed = bool(data.get("completed", false))
	task.claimed = bool(data.get("claimed", false))
	return task