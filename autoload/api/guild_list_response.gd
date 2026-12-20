class_name GuildListResponse
extends RefCounted
## Dados de GET /guilds. Use com result.data; o envelope (ok, code, error)
## continua no Dictionary.

var guilds: Array[Dictionary] = []
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> GuildListResponse:
	var resp := GuildListResponse.new()
	resp.raw = data
	var list: Variant = data.get("items", data.get("guilds", []))
	if list is Array:
		for entry in list:
			if entry is Dictionary:
				resp.guilds.append(entry)
	return resp
