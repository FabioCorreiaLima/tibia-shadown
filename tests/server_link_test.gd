extends SceneTree
## The wire to the server when it falls: says it closed, tries again when asked
## and forgets the try once closed by the game.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/server_link_test.gd
## Prints "SERVER_LINK_TEST_PASSED" and exits 0 on success.

## Nobody answers on this port.
const NOBODY := "ws://127.0.0.1:9/ws"

var _failures: Array[String] = []
var _heard := {"closed": 0, "retry": 0, "opened": 0}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("SERVER_LINK_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	var link: RefCounted = load("res://autoload/network/server_link.gd").new()
	link.opened.connect(func() -> void: _heard["opened"] += 1)
	link.closed.connect(func(_code: int) -> void:
		_heard["closed"] += 1
		link.close()
	)
	link.retry_due.connect(func() -> void: _heard["retry"] += 1)

	_check(link.open(NOBODY) == OK and link.is_connecting() and not link.is_live(), "starts connecting")
	for i in 300:
		link.poll(0.01)
		if _heard["closed"] > 0:
			break
		await create_timer(0.01).timeout
	_check(_heard["closed"] == 1 and _heard["opened"] == 0 and not link.is_connecting(), "says once that nobody answered")

	link.poll(60.0)
	_check(_heard["retry"] == 0, "tries again only when asked")
	link.retry_in(3.0)
	link.poll(2.9)
	_check(_heard["retry"] == 0, "waits its time")
	link.poll(0.2)
	link.poll(60.0)
	_check(_heard["retry"] == 1, "then tries once")
	link.retry_in(3.0)
	link.close()
	link.poll(60.0)
	_check(_heard["retry"] == 1, "leaving gives up the try")

	link.open(NOBODY)
	link.poll(link.CONNECT_SECONDS + 1.0)
	_check(_heard["closed"] == 2, "a server that never welcomes us counts as closed")
	if _failures.is_empty():
		print("SERVER_LINK_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)
