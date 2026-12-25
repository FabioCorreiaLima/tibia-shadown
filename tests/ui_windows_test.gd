extends SceneTree
## What every window shares: lists that scroll instead of growing past the
## screen, cards that answer a tap and not a drag, Esc closing only the window
## on top, one place for messages, and no action sent twice.

const TOWN := "res://world/town/hub_world.tscn"
const REVIVE := "res://ui/scenes/revive_popup.gd"
const UPGRADES := "res://ui/scenes/upgrade_screen.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	root.size = Vector2i(432, 960)
	await _test_tap_card()
	await _test_toasts()
	change_scene_to_file(TOWN)
	await _frames(6)
	await _test_windows()
	await _test_revive()
	await _test_upgrade_choice()
	if _failures.is_empty():
		print("UI_WINDOWS_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _test_tap_card() -> void:
	var taps := [0]
	var card: Control = load("res://ui/scripts/tap_card.gd").new()
	card.size = Vector2(100, 40)
	card.connect("tapped", func() -> void: taps[0] += 1)
	root.add_child(card)
	_mouse(card, true)
	_check(taps[0] == 0, "a press alone picks nothing")
	_mouse(card, false)
	_check(taps[0] == 1, "press and release pick the card")
	_mouse(card, true)
	card.notification(Control.NOTIFICATION_SCROLL_BEGIN)
	_mouse(card, false)
	_check(taps[0] == 1, "a drag that scrolls the list picks nothing")
	_mouse(card, true)
	_mouse(card, false, Vector2(300, 10))
	_check(taps[0] == 1, "letting go outside picks nothing")
	card.free()


func _test_toasts() -> void:
	var toasts: GDScript = load("res://ui/scripts/toasts.gd")
	for text in ["um", "dois", "dois", "três", "quatro"]:
		toasts.say(root, text)
	_check(toasts.shown(root) == PackedStringArray(["dois", "três", "quatro"]), "the last three, none repeated: %s" % [toasts.shown(root)])


func _test_windows() -> void:
	var town := current_scene
	var shell: Dictionary = town.desk.open_modal("Lista", "", Vector2(560, 800))
	_check(not town.player.input.enabled, "the player stands still with a window open")
	var list: VBoxContainer = town.windows.market._add_list(shell["body"], "LongList")
	for i in 60:
		var card: PanelContainer = load("res://ui/scripts/icon_card.gd").for_art("trade", "Linha %d" % i)
		card.add_action(Button.new())
		list.add_child(card)
	await _frames(4)
	var panel: Control = shell["panel"]
	_check(root.get_visible_rect().encloses(panel.get_global_rect()), "a long list stays in the window: %s" % panel.get_global_rect())
	_check((list.get_child(0).find_children("*", "Button", true, false)[0] as Control).mouse_filter == Control.MOUSE_FILTER_PASS, "buttons let a finger drag the list")

	var second: Dictionary = town.desk.open_modal("Por cima", "", Vector2(400, 400))
	await _frames(2)
	_press_cancel()
	await _frames(3)
	_check(not is_instance_valid(second["layer"]) and is_instance_valid(shell["layer"]), "cancel closes only the window on top")
	_press_cancel()
	await _frames(3)
	_check(not is_instance_valid(shell["layer"]), "cancel closes the other one next")
	_check(town.player.input.enabled, "the player walks again")


## "Desistir" while the server takes the gems would lose them and the hunt.
func _test_revive() -> void:
	var popup: Node = load(REVIVE).new()
	var ended := {"gave_up": 0, "revived": 0}
	var server := {"answer": false}
	popup.gems = 50
	popup.pay_revive = func() -> Dictionary:
		while not server["answer"]:
			await process_frame
		return {"ok": true}
	popup.gave_up.connect(func() -> void: ended["gave_up"] += 1)
	popup.revived.connect(func() -> void: ended["revived"] += 1)
	root.add_child(popup)
	popup._on_revive()
	popup._on_give_up()
	_check(ended["gave_up"] == 0, "no giving up while the gems are being taken")
	server["answer"] = true
	await _frames(3)
	_check(ended == {"gave_up": 0, "revived": 1}, "the paid revive happens: %s" % ended)


func _test_upgrade_choice() -> void:
	var screen: Node = load(UPGRADES).instantiate()
	root.add_child(screen)
	var upgrades: Array[AbilityUpgrade] = []
	for id in ["one", "two", "three"]:
		var upgrade := AbilityUpgrade.new()
		upgrade.id = id
		upgrade.name = id
		upgrades.append(upgrade)
	var chosen := []
	screen.upgrade_selected.connect(func(upgrade: AbilityUpgrade) -> void: chosen.append(upgrade.id))
	screen.set_ability_upgrades(upgrades)
	await _frames(2)
	var cards: Array[Node] = screen.card_container.get_children()
	cards[1].select_card()
	cards[2].select_card()
	cards[0].select_card()
	await create_timer(1.5).timeout
	_check(chosen == ["two"], "one choice each time: %s" % [chosen])
	paused = false


func _mouse(card: Control, pressed: bool, at := Vector2(10, 10)) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = at
	card._gui_input(click)


func _press_cancel() -> void:
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		print("FAIL: " + what)
