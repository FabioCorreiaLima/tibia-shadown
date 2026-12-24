extends Control
## The game's first screen: background, logo and a card with one form at a
## time. The forms (ui/scripts/login/) talk to the server; this screen lays
## them out, shows their messages and changes scene.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const CHARACTER_SELECT_SCENE := "res://ui/scenes/CharacterSelectScreen.tscn"
const HUB_SCENE := "res://world/town/hub_world.tscn"
const LOGO: Texture2D = preload("res://ui/art/images/logo_tibia.png")
const CARD_WIDTH := 400.0
## The sign-up form has more to show, so its card is a little wider.
const SIGN_UP_EXTRA_WIDTH := 40.0
## Smallest window width (in the game's units) for the two columns.
const TWO_COLUMN_MIN_WIDTH := 760.0
const TWO_COLUMN_CARD_WIDTH := 860.0
## The server sleeps when nobody plays and takes up to a minute to wake up.
const RESUME_TRIES := 8
const RESUME_WAIT_SECONDS := 4.0

var sign_in_form: SignInForm
var sign_up_form: SignUpForm
var forgot_form: ForgotPasswordForm
var _forms := {}  # mode -> LoginForm
var _mode := "login"
var _logo: TextureRect
var _card: PanelContainer
var _scroll: ScrollContainer
var _center_holder: CenterContainer
var _content_box: VBoxContainer
var _bottom_room: Control
var _laying_out := false


func _ready() -> void:
	theme = PixelUI.PIXEL_THEME.duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(PixelUI.make_background(null, "login"))
	_build_ui()
	resized.connect(_update_layout)
	_update_layout.call_deferred()
	var ended := ApiClient.session_ended
	ApiClient.session_ended = false
	if ApiClient.can_resume():
		_resume.call_deferred()
	elif ended:
		_show_message.call_deferred("Sua sessão terminou. Entre de novo.", PixelUI.LIGHT_TEXT)


func _build_ui() -> void:
	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(safe_area)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6)
	safe_area.add_child(root_vbox)

	root_vbox.add_child(UpdateNotice.new())
	var install := InstallButton.new()
	install.told_how.connect(_show_message.bind(PixelUI.LIGHT_TEXT))
	root_vbox.add_child(install)

	_center_holder = CenterContainer.new()
	_center_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = TouchScroll.new(0, _center_holder)
	_scroll.resized.connect(_update_layout)
	root_vbox.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_theme_constant_override("separation", 10)
	_center_holder.add_child(_content_box)

	_build_logo()
	_build_card()
	show_mode("login")

	var version := PixelUI.make_label("v1.7.1", 12, PixelUI.LIGHT_TEXT, false)
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_vbox.add_child(version)


func _build_logo() -> void:
	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_child(_logo)


## The card with the three forms; show_mode() leaves one of them visible.
func _build_card() -> void:
	_card = PixelUI.make_panel(PixelUI.PEACH, Vector2(300, 0), PixelUI.INK)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_child(_card)

	# Extra room under the card on the sign-up form, so "Iniciar jogo" can be
	# scrolled up clear of a phone browser's bottom bar.
	_bottom_room = Control.new()
	_content_box.add_child(_bottom_room)

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(stack)
	sign_in_form = SignInForm.new()
	sign_up_form = SignUpForm.new()
	forgot_form = ForgotPasswordForm.new()
	_forms = {"login": sign_in_form, "signup": sign_up_form, "forgot": forgot_form}
	for form: LoginForm in _forms.values():
		form.mode_requested.connect(show_mode)
		form.message.connect(_show_message)
		form.busy_changed.connect(_set_busy)
		form.layout_changed.connect(func() -> void: _update_layout.call_deferred())
		stack.add_child(form)
	sign_in_form.signed_in.connect(_go_to.bind(CHARACTER_SELECT_SCENE))
	sign_up_form.submitted.connect(sign_in_form.remember)
	sign_up_form.registered.connect(_on_registered)
	forgot_form.password_changed.connect(_on_password_changed)


## "login", "signup" or "forgot".
func show_mode(mode: String) -> void:
	_mode = mode
	for key: String in _forms:
		(_forms[key] as LoginForm).visible = key == mode
	(_forms[mode] as LoginForm).open(sign_in_form.email_field.text.strip_edges())
	_bottom_room.custom_minimum_size = Vector2(0, 96 if mode == "signup" else 0)
	_scroll.scroll_vertical = 0
	_update_layout.call_deferred()


# ---------------------------------------------------------------- forms
func _show_message(text: String, color: Color) -> void:
	Toasts.say(self, text, color)


func _set_busy(on: bool) -> void:
	for form: LoginForm in _forms.values():
		form.set_busy(on)


## Straight into the town with the new character. Without its save, on to the
## character list instead: the account exists and is already signed in.
func _on_registered(character: Dictionary) -> void:
	if character.is_empty():
		_go_to(CHARACTER_SELECT_SCENE)
		return
	_go_to(HUB_SCENE)


func _on_password_changed(email: String) -> void:
	sign_in_form.fill_email(email)
	show_mode("login")
	_show_message("Senha trocada. Entre com a senha nova.", PixelUI.GREEN)


## Back returns to the sign-in form and, from there, leaves the game.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _mode != "login":
		show_mode("login")
	elif OS.has_feature("mobile"):
		get_tree().quit()


## "Continuar conectado": signs in by itself. The forms are free between two
## tries, so the player can always type another account instead.
func _resume() -> void:
	_show_message("Entrando na sua conta...", PixelUI.LIGHT_TEXT)
	for i in RESUME_TRIES:
		_set_busy(true)
		var result: Dictionary = await ApiClient.resume_session()
		if not is_inside_tree():
			return
		_set_busy(false)
		if result.ok:
			_go_to(CHARACTER_SELECT_SCENE)
			return
		var status := int(result.status)
		if status == 401:
			_show_message("Sua sessão terminou. Entre de novo.", PixelUI.LIGHT_TEXT)
			return
		if status != 0 and status < 500:
			sign_in_form.show_error(result)
			return
		if i == 0:
			_show_message("O servidor está acordando. Já vamos entrar.", PixelUI.LIGHT_TEXT)
		await get_tree().create_timer(RESUME_WAIT_SECONDS).timeout
		# Meanwhile the player may have signed in by hand.
		if not is_inside_tree() or sign_in_form.busy or ApiClient.is_logged_in():
			return
	_show_message(ErrorText.NO_ANSWER, PixelUI.ERROR_TEXT)


func _go_to(scene: String) -> void:
	get_tree().change_scene_to_file(scene)


# ---------------------------------------------------------------- layout
func _update_layout() -> void:
	var window := get_viewport_rect().size
	if window.x <= 0.0 or window.y <= 0.0 or _laying_out:
		return
	_laying_out = true
	# Only the height: the scroll bar showing up changes the width, and
	# following it here would resize the scroll again without end.
	_center_holder.custom_minimum_size = Vector2(0.0, _scroll.size.y)
	# Two columns on the sign-up form when the window is landscape and wide.
	var two_columns := _mode == "signup" and window.x > window.y and window.x >= TWO_COLUMN_MIN_WIDTH
	sign_up_form.set_two_columns(two_columns)
	_fit_card(window, two_columns)
	_fit_logo(window)
	_laying_out = false


func _fit_card(window: Vector2, two_columns: bool) -> void:
	var widest := CARD_WIDTH + (SIGN_UP_EXTRA_WIDTH if _mode == "signup" else 0.0)
	if two_columns:
		widest = TWO_COLUMN_CARD_WIDTH
	var width := clampf(window.x - 44.0, 260.0, widest)
	_card.custom_minimum_size.x = width
	if not two_columns and _card.size.x > width + 1.0:
		# Back from two columns: let the card shrink to its new width.
		_card.reset_size()


func _fit_logo(window: Vector2) -> void:
	var side := clampf(minf(window.x * 0.42, window.y * (0.16 if window.y < 600.0 else 0.22)), 88.0, 200.0)
	if _mode == "signup":
		# The sign-up card is tall, so the logo gets smaller to keep it clear
		# of the title.
		side *= 0.6
	_logo.custom_minimum_size = Vector2(side * 1.15, side * 0.85)
