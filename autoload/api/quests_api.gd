class_name QuestsApi
extends ApiPart
## The story of Mestra Iara: one chapter at a time, each with a prize.

## Every chapter, in order: {key, title, description, requiredLevel, kind,
## target, targetName, amount, reward: {gold, experience, training, items}}.
var chapters: Array = []
## How many are done; the next one is the current.
var done := 0
## How far the current one is.
var progress := 0


func forget() -> void:
	chapters = []
	done = 0
	progress = 0


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/quests")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	chapters = data.get("chapters", [])
	done = int(data.get("done", 0))
	progress = int(data.get("progress", 0))


## The chapter being played; empty when the story is over.
func current() -> Dictionary:
	return chapters[done] if done < chapters.size() else {}


func is_ready() -> bool:
	var chapter := current()
	return not chapter.is_empty() and progress >= int(chapter["amount"]) and PlayerInventory.player_level() >= int(chapter["requiredLevel"])


## Collects the prize of the current chapter and opens the next one.
func claim() -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/quests/%s/claim" % str(current().get("key", "")).uri_encode())
	if answered(result):
		_api.take_balance(result.data)
		_api.character.take_experience(result.data.get("experience"))
		apply(result.data["quests"])
	return result
