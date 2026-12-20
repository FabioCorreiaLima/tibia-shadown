class_name GuildApi
extends RefCounted
## Guild calls: the guild view, creating, joining, answering and leaving.
## ApiClient keeps the public names and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func guild_info() -> GuildView:
	if not _api.has_active_player():
		_api._fail(0, "Entre com sua conta para ver as guildas.")
		return GuildView.new()
	var result: Dictionary = await _api.request("GET", "/players/%d/guild" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		return GuildView.from_dict(result.data)
	return GuildView.new()


func list_guilds(search: String = "") -> GuildListResponse:
	if not _api.has_active_player():
		_api._fail(0, "Entre com sua conta para ver as guildas.")
		return GuildListResponse.new()
	var result: Dictionary = await _api.request("GET", "/guilds?search=%s" % search.uri_encode())
	if result.ok and result.data is Dictionary:
		return GuildListResponse.from_dict(result.data)
	return GuildListResponse.new()


func create_guild(guild_name: String, description: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para fundar uma guilda.")
	var result: Dictionary = await _api.request("POST", "/players/%d/guild" % int(_api.active_player.id), {"name": guild_name, "description": description})
	if result.ok:
		_api.refresh_gems()
	return result



func request_guild(guild_id: int) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("POST", "/players/%d/guild/requests" % int(_api.active_player.id), {"guildId": guild_id})


func cancel_guild_request() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("DELETE", "/players/%d/guild/requests" % int(_api.active_player.id))


func answer_guild_request(request_id: int, accept: bool) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("POST", "/players/%d/guild/requests/%d/%s" % [int(_api.active_player.id), request_id, "accept" if accept else "reject"], {})


func leave_guild() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("POST", "/players/%d/guild/leave" % int(_api.active_player.id), {})


func remove_guild_member(member_id: int) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("POST", "/players/%d/guild/members/%d/remove" % [int(_api.active_player.id), member_id], {})
