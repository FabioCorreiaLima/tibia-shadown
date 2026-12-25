class_name GuildApi
extends ApiPart
## Guild calls: the guild view, creating, joining, answering and leaving.


func mine() -> Dictionary:
	return await _api.player_request("GET", "/guild", null, "Entre com sua conta para ver as guildas.")


func find(search: String = "") -> Dictionary:
	if not _api.has_active_player():
		return _api.fail(0, "Entre com sua conta para ver as guildas.")
	return await _api.request("GET", "/guilds?search=%s" % search.uri_encode())


func create(guild_name: String, description: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/guild", {"name": guild_name, "description": description}, "Entre com sua conta para fundar uma guilda.")
	if result.ok:
		_api.wallet.refresh_gems()
	return result


func ask_in(guild_id: int) -> Dictionary:
	return await _api.player_request("POST", "/guild/requests", {"guildId": guild_id})


func cancel_request() -> Dictionary:
	return await _api.player_request("DELETE", "/guild/requests")


func answer_request(request_id: int, accept: bool) -> Dictionary:
	return await _api.player_request("POST", "/guild/requests/%d/%s" % [request_id, "accept" if accept else "reject"], {})


func leave() -> Dictionary:
	return await _api.player_request("POST", "/guild/leave", {})


func remove_member(member_id: int) -> Dictionary:
	return await _api.player_request("POST", "/guild/members/%d/remove" % member_id, {})
