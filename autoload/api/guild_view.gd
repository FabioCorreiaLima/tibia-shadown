class_name GuildView
extends RefCounted
## Visão da guilda do personagem ativo.

var guild_id: int
var name: String
var description: String
var member_count: int
var max_members: int
var rank: String
var is_member: bool
var pending_request: bool
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> GuildView:
	var view := GuildView.new()
	view.raw = data
	view.guild_id = int(data.get("guildId", data.get("id", 0)))
	view.name = str(data.get("name", ""))
	view.description = str(data.get("description", ""))
	view.member_count = int(data.get("memberCount", 0))
	view.max_members = int(data.get("maxMembers", 0))
	view.rank = str(data.get("rank", ""))
	view.is_member = bool(data.get("isMember", false))
	view.pending_request = bool(data.get("pendingRequest", false))
	return view