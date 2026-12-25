extends SceneTree
## The guild window shows the character's guild, or the ways to find and found one.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	# Guilds open with the level.
	root.get_node("SaveManager").set_class_stat(root.get_node("PlayerInventory").vocation_id(), "level", root.get_node("ApiClient").unlocks.level_for("guild"))
	town.windows.guild.open_guild()
	await _frames(3)
	var rules := {"createCost": 20, "maxMembers": 30, "nameMin": 3, "nameMax": 20, "descriptionMax": 200}
	town.windows.guild.show_guild_view({"rules": rules, "guild": {"id": 4, "name": "Lobos", "description": "Caçadas", "leaderName": "Ana", "members": 2},
		"role": "leader",
		"members": [{"playerId": 1, "name": "Ana", "level": 9, "role": "leader"}, {"playerId": 2, "name": "Bia", "level": 4, "role": "member"}],
		"requests": [{"id": 7, "guildId": 4, "guildName": "Lobos", "playerId": 3, "name": "Caio", "level": 2}], "pendingRequest": null})
	await _frames(2)
	_check(town.find_child("GuildRemove_2", true, false) != null, "leader can remove a member")
	_check(town.find_child("GuildRemove_1", true, false) == null, "leader can't remove themselves")
	_check(town.find_child("GuildAccept_7", true, false) != null and town.find_child("GuildReject_7", true, false) != null, "leader answers requests")
	_check(town.find_child("GuildLeave", true, false) != null, "member can leave")

	town.windows.guild.show_guild_view({"rules": rules, "guild": null, "role": null, "members": [], "requests": [], "pendingRequest": null})
	await _frames(3)
	_check(town.find_child("GuildCreate", true, false) != null, "without a guild, one can be founded")
	_check(town.find_child("GuildSearch", true, false) != null, "without a guild, guilds can be searched")
	var results: VBoxContainer = town.find_child("GuildResults", true, false)
	town.windows.guild.show_guild_results(results, [{"id": 4, "name": "Lobos", "members": 2}])
	await _frames(2)
	_check(town.find_child("GuildAsk_4", true, false) != null, "each result can be asked to join")

	town.windows.guild.show_guild_view({"rules": rules, "guild": null, "pendingRequest": {"id": 7, "guildName": "Lobos"}})
	await _frames(2)
	_check(town.find_child("GuildCancelRequest", true, false) != null, "a pending request can be cancelled")
	_check(ErrorText.of("GUILD_NAME_TAKEN") == "Já existe uma guilda com esse nome.", "error text in Portuguese")
	if _failures.is_empty():
		print("GUILDS_TEST_PASSED")
		quit(0)
	else:
		quit(1)
