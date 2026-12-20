class_name GuildListResponse
extends RefCounted
## Resposta de GET /guilds com a lista de guildas disponíveis.

var guilds: Array[Dictionary]
var raw: Dictionary

func _init() -> void:
	guilds = []
	raw = {}

static func from_dict(data: Dictionary) -> GuildListResponse:
	var resp := GuildListResponse.new()
	resp.raw = data
	var list := data.get("guilds", data.get("list", []))
	if list is Array:
		resp.guilds = list.duplicate()
	return resp