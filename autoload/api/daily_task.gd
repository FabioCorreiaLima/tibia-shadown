class_name DailyTask
extends RefCounted
## Uma tarefa diária do personagem, retornada por GET /players/:id/daily-tasks.

var task_key: String = ""
var title: String = ""
var description: String = ""
var kind: String = ""
var target: int = 0
var progress: int = 0
var reward_gems: int = 0
var completed: bool = false
var claimed: bool = false

static func from_dict(data: Dictionary) -> DailyTask:
	var task := DailyTask.new()
	task.task_key = str(data.get("key", ""))
	task.title = str(data.get("title", ""))
	task.description = str(data.get("description", ""))
	task.kind = str(data.get("kind", ""))
	task.target = int(data.get("target", 0))
	task.progress = int(data.get("progress", 0))
	task.reward_gems = int(data.get("rewardGems", 0))
	task.completed = bool(data.get("done", false))
	task.claimed = bool(data.get("claimed", false))
	return task
