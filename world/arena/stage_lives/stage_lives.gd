class_name StageLives
extends Node
## What happens when the player falls in a stage. Each hunt starts with a few
## hearts: a fall takes one and the player gets back up at once. With no heart
## left, gems pay one more chance; after it the stage is lost.

signal hearts_changed(left: int)

const RevivePopup = preload("res://ui/scenes/revive_popup.gd")
const HEARTS := 2
## Monsters this close are knocked out when the player gets back up.
const CLEAR_RADIUS := 220.0

var hearts := HEARTS
var _player: Player
var _gems_used := false


func _init(player: Player) -> void:
	name = "StageLives"
	_player = player
	player.health_component.hold_death = true
	player.health_component.downed.connect(_on_player_downed)


func _on_player_downed() -> void:
	if hearts > 0:
		hearts -= 1
		hearts_changed.emit(hearts)
		_get_up()
	elif not _gems_used:
		_offer_gems()
	else:
		_player.health_component.finish_death()


func _offer_gems() -> void:
	var popup := RevivePopup.new()
	popup.cost = ApiClient.stages.revive_cost
	popup.gems = ApiClient.wallet.gems
	popup.pay_revive = ApiClient.stages.revive
	ApiClient.wallet.gems_changed.connect(popup.set_gems)
	popup.revived.connect(_on_gems_paid)
	popup.gave_up.connect(_on_gave_up)
	add_child(popup)
	get_tree().paused = true


func _on_gems_paid() -> void:
	_gems_used = true
	get_tree().paused = false
	_get_up()


func _on_gave_up() -> void:
	get_tree().paused = false
	_player.health_component.finish_death()


func _get_up() -> void:
	var health := _player.health_component
	health.revive(health.max_health)
	PortalEffects.teleport(_player.get_parent(), "verdant", _player.position)
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMY):
		var body := enemy as Node2D
		if body == null or body.is_in_group(Groups.BOSS):
			continue
		if body.global_position.distance_to(_player.global_position) <= CLEAR_RADIUS:
			var enemy_health := body.get_node_or_null("HealthComponent") as HealthComponent
			if enemy_health != null:
				enemy_health.damage(enemy_health.max_health)
