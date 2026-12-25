extends SceneTree
## The character list: one card per character, one marked at a time, and a
## double tap plays. Without a session the screen goes back to the login.

const SCREEN := "res://ui/scenes/CharacterSelectScreen.tscn"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("ApiClient").logout()
	change_scene_to_file(SCREEN)
	await process_frame
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path.ends_with("LoginScreen.tscn"), "no session goes to the login")

	var screen: Control = load(SCREEN).instantiate()
	root.add_child(screen)
	var players: Array[Dictionary] = [{"id": 1, "name": "Ana"}, {"id": 2, "name": "Bia"}]
	var classes: Array[String] = ["knight", "druid"]
	screen._show_players(players, classes)
	_check(screen._cards.size() == 2 and screen._selected == 0, "two cards, the first one marked")
	_check(not screen._play_button.disabled, "Jogar is ready")
	var doubles := [0]
	screen._cards[1].picked_twice.disconnect(screen.play)
	screen._cards[1].picked_twice.connect(func() -> void: doubles[0] += 1)
	_tap(screen._cards[1])
	_check(screen._selected == 1 and doubles[0] == 0, "one tap marks the card")
	_tap(screen._cards[1])
	_check(doubles[0] == 1, "two taps play")

	screen._limit = 2
	screen._show_players(players, classes)
	screen.open_create_panel()
	_check(screen._create_button.disabled and screen._create_panel == null, "a full account creates no other")
	_check(screen._count.text.contains("2 de 2"), "the list says how many fit: %s" % screen._count.text)
	screen._limit = 6
	screen._show_players(players, classes)
	_check(not screen._create_button.disabled, "with room the button is back")

	screen.open_create_panel()
	var panel: Control = screen._create_panel
	screen.open_create_panel()
	_check(screen._create_panel == panel, "only one creation panel")
	var said := []
	panel.message.connect(func(text: String, _color: Color) -> void: said.append(text))
	panel.form.name_field.text = "A1"
	panel.submit()
	_check(said.size() == 1 and said[0].contains("3 a 29"), "a bad name is explained: %s" % [said])

	var none: Array[Dictionary] = []
	var no_classes: Array[String] = []
	screen._show_players(none, no_classes)
	_check(screen._selected == -1 and screen._play_button.disabled, "an empty list has nothing to play")

	# A device that stays signed in is only forgotten after a yes.
	RememberedLogin.keep(root.get_node("ApiClient").base_url, "a-token-of-this-device")
	screen._loading = false
	screen._leave()
	_check(screen.has_node("ConfirmDialog") and root.get_node("ApiClient").account.can_resume(), "leaving asks first")
	RememberedLogin.clear()

	if not _failed:
		print("CHARACTER_SELECT_TEST_PASSED")
	quit(1 if _failed else 0)


func _tap(card: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	for pressed: bool in [true, false]:
		event.pressed = pressed
		card._gui_input(event)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("CHARACTER_SELECT_TEST_FAILED: " + what)
