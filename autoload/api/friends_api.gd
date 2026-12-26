class_name FriendsApi
extends ApiPart
## The friends of the character, the requests and the messages between them.

## How many requests and messages wait for the character.
signal waiting_changed(waiting: int)

const FRIEND := "friend"
## Asked by this character, waiting for the other one.
const SENT := "sent"
## Asked by the other one, waiting for this character.
const RECEIVED := "received"

var waiting := 0
## [{playerId, name, level, vocation, status, unread, online}]
var list: Array = []
## Most friends a character has room for.
var most := 0


func forget() -> void:
	list = []
	set_waiting(0)


func refresh() -> Dictionary:
	return _taken(await _api.player_request("GET", "/friends"))


func ask(player_name: String) -> Dictionary:
	return _taken(await _api.player_request("POST", "/friends", {"name": player_name}))


func accept(player_id: int) -> Dictionary:
	return _taken(await _api.player_request("POST", "/friends/%d/accept" % player_id))


## Ends a friendship, refuses a request or takes one back.
func remove(player_id: int) -> Dictionary:
	return _taken(await _api.player_request("DELETE", "/friends/%d" % player_id))


## The last messages with a friend: {maxLength, messages: [{id, from, text, at}]}.
## Reading them marks them as read.
func messages(player_id: int) -> Dictionary:
	return await _api.player_request("GET", "/friends/%d/messages" % player_id)


func write(player_id: int, text: String) -> Dictionary:
	return await _api.player_request("POST", "/friends/%d/messages" % player_id, {"text": text})


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	list = data.get("friends", [])
	most = int(data.get("mostFriends", most))
	set_waiting(list.reduce(func(sum: int, friend: Dictionary) -> int:
		return sum + int(friend["unread"]) + (1 if friend["status"] == RECEIVED else 0), 0))


## The part of the town's first answer: {waiting}.
func apply_waiting(data: Dictionary) -> void:
	set_waiting(int(data.get("waiting", 0)))


func set_waiting(amount: int) -> void:
	waiting = amount
	waiting_changed.emit(waiting)


func _taken(result: Dictionary) -> Dictionary:
	if answered(result):
		apply(result.data)
	return result
