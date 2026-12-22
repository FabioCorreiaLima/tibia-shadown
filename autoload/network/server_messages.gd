class_name ServerMessages
extends RefCounted
## Reads the messages of the game server: keeps only the fields the game uses,
## cut to sane sizes. Nothing here changes the state; NetworkManager does.

const NAME_LIMIT := 32
const KEY_LIMIT := 64
const OUTFIT_LIMIT := 32
const CHAT_LIMIT := 120
const NOTICE_LIMIT := 160
const GUILD_LIMIT := 20
const REASON_LIMIT := 40
const RAID_INVADERS_LIMIT := 40
const PORTAL_SECONDS_LIMIT := 10.0


## A text field, never longer than the limit.
static func text(message: Dictionary, key: String, limit: int = NAME_LIMIT) -> String:
	return str(message.get(key, "")).substr(0, limit)


static func position(message: Dictionary) -> Vector2:
	return Vector2(float(message.get("x", 0)), float(message.get("y", 0)))


## Another player as the town draws them: {name, vocation, outfit, level, pos, anim, time}.
static func remote_player(player: Dictionary) -> Dictionary:
	return {
		"name": text(player, "name"),
		"vocation": str(player.get("vocation", "knight")).to_lower().substr(0, 16),
		"outfit": text(player, "outfit", OUTFIT_LIMIT),
		"level": int(player.get("level", 1)),
		"pos": position(player),
		"anim": str(player.get("anim", "idle")) + str(player.get("dir", "down")),
		"time": Time.get_ticks_msec(),
	}


static func chat_channel(channel: String) -> String:
	return "guild" if channel == "guild" else "global"


## A chat line: {channel, name, text}.
static func chat_line(message: Dictionary) -> Dictionary:
	return {
		"channel": chat_channel(str(message.get("channel", "global"))),
		"name": text(message, "name"),
		"text": text(message, "text", CHAT_LIMIT),
	}


static func guild_name(message: Dictionary) -> String:
	var guild: Variant = message.get("guild")
	return text(guild, "name", GUILD_LIMIT) if guild is Dictionary else ""


## The world invasion: {active, endsAt, invaders: [{id, pos, hp, max, boss}]}.
static func raid(message: Dictionary) -> Dictionary:
	var invaders: Array = []
	var raw: Variant = message.get("invaders", [])
	if raw is Array:
		for invader in (raw as Array).slice(0, RAID_INVADERS_LIMIT):
			if invader is Dictionary:
				invaders.append({
					"id": int(invader.get("id", 0)),
					"pos": position(invader),
					"hp": maxf(0.0, float(invader.get("hp", 0))),
					"max": maxf(1.0, float(invader.get("max", 1))),
					"boss": text(invader, "boss", KEY_LIMIT),
				})
	var ends: Variant = message.get("endsAt")
	return {
		"active": bool(message.get("active", false)),
		"endsAt": float(ends) if ends != null else 0.0,
		"invaders": invaders,
	}
