class_name NetPart
extends RefCounted
## One subject of the online world (the room, the chat, the invasion...): the
## messages of the server about it and what the game sends. NetworkManager has
## one of each and the connection they share.

var _net: Node


func _init(net: Node) -> void:
	_net = net


## Message type ("t") -> who takes care of it. A new message of the server
## needs one line in the part it is about, and its function.
func handlers() -> Dictionary:
	return {}


## The connection is gone and, with it, everything that needs one.
func on_closed() -> void:
	pass


## The character left the online world.
func on_left() -> void:
	pass
