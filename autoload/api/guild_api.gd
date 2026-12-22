class_name GuildApi
extends RefCounted
## Guild calls: the guild view, creating, joining, answering and leaving.
## ApiClient keeps the public names and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func guild_info() -> Dictionary:
	return await _api.player_request("GET", "/guild", null, "Entre com sua conta para ver as guildas.")


func list_guilds(search: String = "") -> Dictionary:
	if not _api.has_active_player():
		return _api.fail(0, "Entre com sua conta para ver as guildas.")
	return await _api.request("GET", "/guilds?search=%s" % search.uri_encode())


func create_guild(guild_name: String, description: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/guild", {"name": guild_name, "description": description}, "Entre com sua conta para fundar uma guilda.")
	if result.ok:
		_api.refresh_gems()
	return result


func request_guild(guild_id: int) -> Dictionary:
	return await _api.player_request("POST", "/guild/requests", {"guildId": guild_id})


func cancel_guild_request() -> Dictionary:
	return await _api.player_request("DELETE", "/guild/requests")


func answer_guild_request(request_id: int, accept: bool) -> Dictionary:
	return await _api.player_request("POST", "/guild/requests/%d/%s" % [request_id, "accept" if accept else "reject"], {})


func leave_guild() -> Dictionary:
	return await _api.player_request("POST", "/guild/leave", {})


func remove_guild_member(member_id: int) -> Dictionary:
	return await _api.player_request("POST", "/guild/members/%d/remove" % member_id, {})
