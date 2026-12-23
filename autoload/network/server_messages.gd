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
const RAID_BLOWS_LIMIT := 60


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


## The world invasion: {active, endsAt, invaders: [{id, pos, hp, max}], portal}. The portal is
## {boss, pos}, empty while there are monsters in the square.
static func raid(message: Dictionary) -> Dictionary:
	var invaders: Array = []
	var raw: Variant = message.get("invaders", [])
	if raw is Array:
		for invader in (raw as Array).slice(0, RAID_INVADERS_LIMIT):
			if invader is Dictionary:
				var one := raid_life(invader)
				one["id"] = int(invader.get("id", 0))
				invaders.append(one)
	var portal: Variant = message.get("portal")
	return {
		"active": bool(message.get("active", false)),
		"endsAt": _ends_at(message),
		"invaders": invaders,
		"portal": {"boss": text(portal, "boss", KEY_LIMIT), "pos": position(portal)} if portal is Dictionary else {},
	}


## Where a monster of the invasion stands and its life: {pos, hp, max}.
static func raid_life(message: Dictionary) -> Dictionary:
	return {
		"pos": position(message),
		"hp": maxf(0.0, float(message.get("hp", 0))),
		"max": maxf(1.0, float(message.get("max", 1))),
	}


## Who hit which monster of the invasion: [{by, on}].
static func raid_blows(message: Dictionary) -> Array[Dictionary]:
	var blows: Array[Dictionary] = []
	var raw: Variant = message.get("blows")
	if raw is Array:
		for pair in (raw as Array).slice(0, RAID_BLOWS_LIMIT):
			if pair is Array and (pair as Array).size() == 2:
				blows.append({"by": int(pair[0]), "on": int(pair[1])})
	return blows


## The arena of the boss as this character enters: {id, boss, pos, hp, max, endsAt, you, map}.
## Empty when the message has no map or no known place.
static func raid_arena(message: Dictionary) -> Dictionary:
	if not message.get("map") is Dictionary or not message.get("you") is Dictionary:
		return {}
	var opened := raid_life(message)
	opened.merge({
		"id": int(message.get("id", 0)),
		"boss": text(message, "boss", KEY_LIMIT),
		"endsAt": _ends_at(message),
		"you": position(message["you"]),
		"map": message["map"],
	})
	return opened


static func _ends_at(message: Dictionary) -> float:
	var ends: Variant = message.get("endsAt")
	return float(ends) if ends != null else 0.0


## The live fight as it opens: {you, countdown, seconds, walk_speed, map,
## fighters: [{name, level, vocation, outfit, spells, pos, anim, hp, max, guard} x2]}.
## Empty when the message doesn't have two fighters.
static func arena(message: Dictionary) -> Dictionary:
	var raw: Variant = message.get("fighters")
	if not raw is Array or (raw as Array).size() != 2 or not message.get("map") is Dictionary:
		return {}
	var fighters: Array = []
	for fighter: Dictionary in raw:
		var whole := remote_player(fighter)
		whole.merge(_arena_fighter(fighter), true)
		whole["spells"] = fighter["spells"] if fighter.get("spells") is Array else []
		fighters.append(whole)
	return {
		"you": clampi(int(message.get("you", 1)), 1, 2),
		"countdown": _seconds(message, "countdownMs"),
		"seconds": _seconds(message, "fightMs"),
		"walk_speed": float(message.get("walkSpeed", 100)),
		"map": message["map"],
		"fighters": fighters,
	}


static func _arena_fighter(fighter: Dictionary) -> Dictionary:
	return {
		"pos": position(fighter),
		"anim": str(fighter.get("anim", "idle")) + str(fighter.get("dir", "down")),
		"hp": maxi(0, int(fighter.get("hp", 0))),
		"max": maxi(1, int(fighter.get("max", 1))),
	}


static func _seconds(message: Dictionary, key: String) -> float:
	return maxf(0.0, float(message.get(key, 0))) / 1000.0


## Where the fight is now: {to_start, left, fighters: [{pos, anim, hp, max} x2]}.
## `opened` is what arena() gave, used when a side is missing.
static func arena_state(message: Dictionary, opened: Dictionary) -> Dictionary:
	var fighters: Array = opened["fighters"]
	var raw: Variant = message.get("fighters")
	if raw is Array and (raw as Array).size() == 2:
		fighters = (raw as Array).map(_arena_fighter)
	return {"to_start": _seconds(message, "toStart"), "left": _seconds(message, "left"), "fighters": fighters}


## A spell someone cast: {by, spell, kind, from, to}.
static func arena_cast(message: Dictionary) -> Dictionary:
	return {
		"by": clampi(int(message.get("by", 1)), 1, 2),
		"spell": text(message, "spell", KEY_LIMIT),
		"kind": text(message, "kind"),
		"from": position(message),
		"to": Vector2(float(message.get("tx", 0)), float(message.get("ty", 0))),
	}


## Life lost to a spell or given back: {on, spell, amount, crit, heal}.
static func arena_life(message: Dictionary, heal: bool) -> Dictionary:
	return {
		"on": clampi(int(message.get("on", 1)), 1, 2),
		"spell": text(message, "spell", KEY_LIMIT),
		"amount": maxi(0, int(message.get("amount", 0))),
		"crit": bool(message.get("crit", false)),
		"heal": heal,
	}


## How the fight ended: {winner (0 is a draw), reason, counted, gold, points}.
static func arena_end(message: Dictionary) -> Dictionary:
	var winner: Variant = message.get("winner")
	var duel: Dictionary = message["duel"] if message.get("duel") is Dictionary else {}
	return {
		"winner": int(winner) if winner != null else 0,
		"reason": text(message, "reason"),
		"counted": bool(message.get("counted", false)),
		"gold": int(duel.get("goldGained", 0)),
		"points": duel["points"] if duel.get("points") is Dictionary else {},
	}
