class_name TownNews
extends Node
## Tells the player what the server says while they are in town: chat,
## invasions, duels, prizes and the day's events.

var _hub: HubWorld


func setup(hub: HubWorld) -> void:
	_hub = hub
	_hear_network()
	_hear_api()


func _hear_network() -> void:
	NetworkManager.status_changed.connect(_hub.hud.top.show_net_status)
	NetworkManager.server_error.connect(_hub.toast)
	NetworkManager.chat.received.connect(func(_channel: String, _from: String, _text: String) -> void: _hub.hud.refresh_chat())
	NetworkManager.friends.news.connect(_on_friend_news)
	NetworkManager.raid.changed.connect(_hub.raid.sync)
	NetworkManager.raid.started.connect(func(_count: int) -> void:
		_hub.notice("Invasão! Monstros cercam a praça. Quem lutar ganha ouro."))
	NetworkManager.raid.ended.connect(func(won: bool) -> void:
		_hub.notice("A cidade venceu a invasão!" if won else "Os invasores foram embora antes de cair."))
	NetworkManager.raid.rewarded.connect(func(gold: int, gems: int, gear: Dictionary) -> void:
		_hub.notice(GearNews.raid_prize(gold, gems, gear)))
	_hub.raid.player_knocked_out.connect(func(seconds: float) -> void:
		_hub.notice("Você caiu! De volta à luta em %d segundos." % int(seconds)))
	_hub.raid.portal_opened.connect(func(boss_name: String) -> void:
		_hub.notice("A praça está livre! %s espera atrás do portal vermelho." % boss_name))
	NetworkManager.duels.sent.connect(func(_id: int, to_name: String) -> void:
		_hub.notice("Convite de duelo enviado para %s." % to_name))
	var invites := _hub.windows.duel_invites
	NetworkManager.duels.invited.connect(invites.on_invited)
	NetworkManager.duels.declined.connect(invites.on_declined)
	NetworkManager.duels.cancelled.connect(invites.on_cancelled)
	NetworkManager.duels.finished.connect(_hub.windows.duels.show_duel_result)
	NetworkManager.arena.waiting_changed.connect(_hub.windows.duels.on_arena_waiting)


func _hear_api() -> void:
	var top := _hub.hud.top
	ApiClient.sync_failed.connect(_hub.toast)
	ApiClient.daily.creature_changed.connect(top.on_daily_creature)
	ApiClient.daily.boss_changed.connect(top.on_daily_boss)
	ApiClient.daily.events_changed.connect(top.on_timed_events)
	ApiClient.wallet.gems_changed.connect(top.on_gems_changed)
	ApiClient.friends.waiting_changed.connect(_hub.hud.show_waiting)
	_hub.hud.events_refresh_due.connect(_refresh_day)


## With the friends open, their window shows it by itself.
func _on_friend_news() -> void:
	if _hub.windows.friends.is_open():
		return
	await ApiClient.friends.refresh()
	if ApiClient.friends.waiting > 0:
		_hub.notice("Novidade dos seus amigos: abra Menu > Amigos.")


## Shows what is already known.
func show_known() -> void:
	_hub.raid.sync(NetworkManager.raid.view)
	_hub.hud.top.on_daily_creature(ApiClient.daily.creature)
	_hub.hud.top.on_daily_boss(ApiClient.daily.boss)
	_hub.hud.top.on_timed_events(ApiClient.daily.events)
	_hub.hud.top.on_gems_changed(ApiClient.wallet.gems)
	_hub.hud.show_waiting(ApiClient.friends.waiting)
	_hub.hud.refresh_chat()


## What changes by the clock: the events and, when the day turns, its creature and boss.
func _refresh_day() -> void:
	ApiClient.daily.refresh_events()
	ApiClient.daily.refresh_creature()
	ApiClient.daily.refresh_boss()
