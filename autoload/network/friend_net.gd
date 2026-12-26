class_name FriendNet
extends NetPart
## The server says when something of the friends is waiting: a request, an
## answer or a message. What it is comes from ApiClient.friends.

signal news


func handlers() -> Dictionary:
	return {"friend_news": func(_message: Dictionary) -> void: news.emit()}
