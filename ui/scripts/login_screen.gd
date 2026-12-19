extends Control

const CHARACTER_SELECT_SCENE := "res://ui/scenes/CharacterSelectScreen.tscn"
const HUB_SCENE := "res://world/town/hub_world.tscn"
const CharacterForm = preload("res://ui/scripts/character_form.gd")
const DEFAULT_LOGIN_LOGO: Texture2D = preload("res://ui/art/images/logo_tibia.png")
const ICON_GOOGLE: Texture2D = preload("res://ui/art/icons/google.png")
const ICON_FACEBOOK: Texture2D = preload("res://ui/art/icons/facebook.png")
const ICON_X: Texture2D = preload("res://ui/art/icons/x.png")
const ICON_EYE_OPEN: Texture2D = preload("res://ui/art/icons/eye_open.png")
const ICON_EYE_CLOSED: Texture2D = preload("res://ui/art/icons/eye_closed.png")
const ICON_BACK: Texture2D = preload("res://ui/art/icons/back.png")
const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

const COLOR_PEACH := PixelUI.PEACH
const COLOR_INK := PixelUI.INK
const COLOR_TERRACOTTA := PixelUI.TERRACOTTA
const COLOR_LINE := Color("#A8843E")

@export var background_art: Texture2D
@export var logo_art: Texture2D
@export var pixel_font: Font
@export var panel_frame_art: Texture2D
@export var max_card_width: float = 400.0

var _email_field: LineEdit
var _password_field: LineEdit
var _card: PanelContainer
var _logo: TextureRect
var _remember_me: bool = false
var _busy := false
var _scroll: ScrollContainer
var _center_holder: CenterContainer
var _content_box: VBoxContainer
var _bottom_room: Control
var _login_form: VBoxContainer
var _signup_form: VBoxContainer
var _signup_mode := false
var _forgot_form: VBoxContainer
var _forgot_email: LineEdit
var _forgot_code: LineEdit
var _forgot_password: LineEdit
var _forgot_repeat: LineEdit
var _forgot_ask_box: VBoxContainer
var _forgot_code_box: VBoxContainer
var _forgot_info: Label
var _send_code_button: Button
var _reset_button: Button
var _laying_out := false
var _signup_email: LineEdit
var _signup_password: LineEdit
var _signup_repeat: LineEdit
var _character_form
var _start_button: Button
## Sign-up: account fields and character side by side on a wide landscape
## window, one above the other on a phone.
var _signup_columns: BoxContainer
var _two_columns := false
## Smallest window width (in the game's units) for the two columns.
const TWO_COLUMN_MIN_WIDTH := 760.0
const TWO_COLUMN_CARD_WIDTH := 860.0
var _enter_button: Button


func _ready() -> void:
	theme = PixelUI.PIXEL_THEME.duplicate()
	if pixel_font != null:
		theme.default_font = pixel_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_ui()
	resized.connect(_update_responsive_layout)
	call_deferred("_update_responsive_layout")


func _build_background() -> void:
	add_child(PixelUI.make_background(background_art, "login"))

	# Escurecimento sutil para melhorar contraste do logo e do card em qualquer resolução
	var scrim := ColorRect.new()
	scrim.name = "BackgroundScrim"
	scrim.color = Color(0.05, 0.06, 0.10, 0.0)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)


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

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.resized.connect(_update_responsive_layout)
	root_vbox.add_child(_scroll)

	_center_holder = CenterContainer.new()
	_center_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_center_holder)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_theme_constant_override("separation", 10)
	_center_holder.add_child(_content_box)

	# Logo
	var chosen_logo: Texture2D = logo_art if logo_art != null else DEFAULT_LOGIN_LOGO
	_logo = TextureRect.new()
	_logo.texture = chosen_logo
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(180, 150)
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_child(_logo)

	# Card principal: entrar ou criar conta
	_card = PixelUI.make_panel(COLOR_PEACH, Vector2(300, 0), COLOR_INK, panel_frame_art)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_child(_card)

	# Extra room under the card on the sign-up form, so "Iniciar jogo" can be
	# scrolled up clear of a phone browser's bottom bar.
	_bottom_room = Control.new()
	_bottom_room.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_box.add_child(_bottom_room)

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(stack)
	_login_form = _build_login_form()
	stack.add_child(_login_form)
	_signup_form = _build_signup_form()
	stack.add_child(_signup_form)
	_forgot_form = _build_forgot_form()
	stack.add_child(_forgot_form)
	_show_mode("login")
	_let_touch_drags_scroll(_content_box)
	get_tree().node_added.connect(_on_node_added)

	# Rodapé de versão
	var version := PixelUI.make_label("v1.7.1", 12, PixelUI.LIGHT_TEXT, false)
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_vbox.add_child(version)


func _build_login_form() -> VBoxContainer:
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)

# Increased font sizes for mobile readability (360px-430px phones)
	form.add_child(PixelUI.make_label("Início da jornada", 32, PixelUI.GOLD, true))
	form.add_child(PixelUI.make_label("Entre para continuar sua aventura", 18, PixelUI.MUTED_TEXT, true))

	_email_field = _add_field(form, "E-mail", "seu@email.com")
	_email_field.virtual_keyboard_type = _web_safe_keyboard(LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_remember_me = SaveManager.get_remember_me()
	if _remember_me and not SaveManager.get_last_email().is_empty():
		_email_field.text = SaveManager.get_last_email()
	_password_field = _add_password(form, "Senha", "Sua senha")
	_email_field.text_submitted.connect(func(_txt: String) -> void: _password_field.grab_focus())
	_password_field.text_submitted.connect(func(_txt: String) -> void: _submit_login())

	# Lembrar-me + Esqueceu a senha
	var options_row := HBoxContainer.new()
	options_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_row.add_theme_constant_override("separation", 6)
	form.add_child(options_row)

	var remember_check := CheckButton.new()
	remember_check.text = "Lembrar-me"
	remember_check.button_pressed = _remember_me
	remember_check.toggled.connect(func(pressed: bool) -> void: _remember_me = pressed)
	_apply_font(remember_check, 18)
	remember_check.add_theme_color_override("font_color", COLOR_INK)
	remember_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_row.add_child(remember_check)

	var forgot_link := _make_link_button("Esqueceu a senha?", HORIZONTAL_ALIGNMENT_RIGHT)
	forgot_link.size_flags_horizontal = Control.SIZE_SHRINK_END
	forgot_link.pressed.connect(func() -> void: _show_mode("forgot"))
	options_row.add_child(forgot_link)

	_enter_button = PixelUI.make_button("Entrar", Vector2(0, 48), true)
	_enter_button.pressed.connect(_submit_login)
	form.add_child(_enter_button)

	var create_button := PixelUI.make_button("Criar conta", Vector2(0, 42))
	create_button.pressed.connect(func() -> void: _show_mode("signup"))
	form.add_child(create_button)

	# Social login
	form.add_child(PixelUI.make_label("Ou entrar com", 13, PixelUI.MUTED_TEXT, true))
	var social_row := HBoxContainer.new()
	social_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	social_row.alignment = BoxContainer.ALIGNMENT_CENTER
	social_row.add_theme_constant_override("separation", 10)
	form.add_child(social_row)

	var marks := {"Google": ICON_GOOGLE, "Facebook": ICON_FACEBOOK, "X": ICON_X}
	for provider in marks:
		var social_btn := PixelUI.make_button("", Vector2(48, 42))
		PixelUI.skin_button(social_btn, "navy")
		social_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		social_btn.tooltip_text = "Entrar com %s" % provider
		social_btn.pressed.connect(func() -> void:
			PixelUI.show_toast(self, "Login com %s em desenvolvimento." % provider, PixelUI.BLUE)
		)
		_put_icon(social_btn, marks[provider], 24)
		social_row.add_child(social_btn)
	return form


func _build_signup_form() -> VBoxContainer:
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)

	form.add_child(PixelUI.make_label("Comece sua jornada", 32, PixelUI.GOLD, true))
	form.add_child(PixelUI.make_label("Crie sua conta e seu primeiro personagem", 18, PixelUI.MUTED_TEXT, true))

	_signup_columns = BoxContainer.new()
	_signup_columns.vertical = true
	_signup_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_signup_columns.add_theme_constant_override("separation", 10)
	form.add_child(_signup_columns)
	var account_col := VBoxContainer.new()
	account_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	account_col.add_theme_constant_override("separation", 10)
	_signup_columns.add_child(account_col)
	var character_col := VBoxContainer.new()
	character_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_col.add_theme_constant_override("separation", 10)
	_signup_columns.add_child(character_col)

	_signup_email = _add_field(account_col, "E-mail", "seu@email.com")
	_signup_email.virtual_keyboard_type = _web_safe_keyboard(LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_signup_password = _add_password(account_col, "Senha", "6 letras ou mais")
	_signup_repeat = _add_password(account_col, "Repita a senha", "Digite a senha de novo")
	_signup_email.text_submitted.connect(func(_txt: String) -> void: _signup_password.grab_focus())
	_signup_password.text_submitted.connect(func(_txt: String) -> void: _signup_repeat.grab_focus())
	_signup_repeat.text_submitted.connect(func(_txt: String) -> void: _character_form.name_field.grab_focus())

	# Divisor "Crie seu personagem"
	var divider := HBoxContainer.new()
	divider.add_theme_constant_override("separation", 8)
	character_col.add_child(divider)
	for i in 2:
		var line := ColorRect.new()
		line.color = COLOR_LINE
		line.custom_minimum_size = Vector2(0, 2)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		divider.add_child(line)
		if i == 0:
			var divider_label := PixelUI.make_label("Crie seu personagem", 20, PixelUI.GOLD, true)
			divider_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			divider_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			divider.add_child(divider_label)

	_character_form = CharacterForm.new()
	character_col.add_child(_character_form)

	_start_button = PixelUI.make_button("Iniciar jogo", Vector2(0, 48), true)
	_start_button.pressed.connect(_submit_register)
	form.add_child(_start_button)

	var back_link := _make_link_button("Já tenho conta? Entrar", HORIZONTAL_ALIGNMENT_CENTER)
	back_link.pressed.connect(func() -> void: _show_mode("login"))
	form.add_child(back_link)
	return form


## "Esqueci a senha": first the e-mail, then the code that arrives
## there and the new password.
func _build_forgot_form() -> VBoxContainer:
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)

	form.add_child(PixelUI.make_label("Recuperar senha", 32, PixelUI.GOLD, true))
	_forgot_info = PixelUI.make_label("", 18, PixelUI.MUTED_TEXT, true)
	_forgot_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(_forgot_info)

	_forgot_ask_box = VBoxContainer.new()
	_forgot_ask_box.add_theme_constant_override("separation", 10)
	form.add_child(_forgot_ask_box)
	_forgot_email = _add_field(_forgot_ask_box, "E-mail da conta", "seu@email.com")
	_forgot_email.virtual_keyboard_type = _web_safe_keyboard(LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	_forgot_email.text_submitted.connect(func(_txt: String) -> void: _submit_forgot())
	_send_code_button = PixelUI.make_button("Enviar código", Vector2(0, 48), true)
	_send_code_button.pressed.connect(_submit_forgot)
	_forgot_ask_box.add_child(_send_code_button)

	_forgot_code_box = VBoxContainer.new()
	_forgot_code_box.add_theme_constant_override("separation", 10)
	form.add_child(_forgot_code_box)
	_forgot_code = _add_field(_forgot_code_box, "Código", "6 números")
	_forgot_code.max_length = 6
	_forgot_code.virtual_keyboard_type = _web_safe_keyboard(LineEdit.KEYBOARD_TYPE_NUMBER)
	_forgot_password = _add_password(_forgot_code_box, "Nova senha", "6 letras ou mais")
	_forgot_repeat = _add_password(_forgot_code_box, "Repita a nova senha", "Digite a senha de novo")
	_forgot_code.text_submitted.connect(func(_txt: String) -> void: _forgot_password.grab_focus())
	_forgot_password.text_submitted.connect(func(_txt: String) -> void: _forgot_repeat.grab_focus())
	_forgot_repeat.text_submitted.connect(func(_txt: String) -> void: _submit_reset())
	_reset_button = PixelUI.make_button("Trocar senha", Vector2(0, 48), true)
	_reset_button.pressed.connect(_submit_reset)
	_forgot_code_box.add_child(_reset_button)
	var again_link := _make_link_button("Não chegou? Enviar outro código", HORIZONTAL_ALIGNMENT_CENTER)
	again_link.pressed.connect(func() -> void: _show_forgot_step(false))
	_forgot_code_box.add_child(again_link)

	var back_link := _make_link_button("Voltar para Entrar", HORIZONTAL_ALIGNMENT_CENTER)
	back_link.icon = ICON_BACK
	back_link.expand_icon = false
	back_link.add_theme_constant_override("icon_max_width", 18)
	# Shrunk to its text so the arrow sits right next to the words.
	back_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_link.pressed.connect(func() -> void: _show_mode("login"))
	form.add_child(back_link)
	return form


func _show_forgot_step(code_step: bool) -> void:
	_forgot_ask_box.visible = not code_step
	_forgot_code_box.visible = code_step
	if code_step:
		_forgot_info.text = "Se %s tiver uma conta, o código chega em alguns minutos. Ele vale por 30 minutos. Confira também a caixa de spam." % _forgot_email.text.strip_edges()
	else:
		_forgot_info.text = "Digite o e-mail da sua conta e enviaremos um código de 6 números para criar uma senha nova."
	call_deferred("_update_responsive_layout")


func _submit_forgot() -> void:
	if _busy:
		return
	var email := _forgot_email.text.strip_edges()
	if not email.contains("@") or not email.contains("."):
		PixelUI.show_toast(self, "Digite um e-mail válido.", PixelUI.TERRACOTTA)
		return
	_set_busy(true)
	PixelUI.show_toast(self, "Enviando o código...", PixelUI.PEACH)
	var result: Dictionary = await ApiClient.forgot_password(email)
	_set_busy(false)
	if result.get("ok", false):
		_forgot_code.text = ""
		_show_forgot_step(true)
		_forgot_code.grab_focus()
		return
	if int(result.get("status", 0)) == 503:
		PixelUI.show_toast(self, "A recuperação de senha ainda não está ligada no servidor.", PixelUI.TERRACOTTA)
		return
	_show_error(result)


func _submit_reset() -> void:
	if _busy:
		return
	var code := _forgot_code.text.strip_edges()
	var password := _forgot_password.text
	if code.length() != 6 or not code.is_valid_int():
		PixelUI.show_toast(self, "O código tem 6 números.", PixelUI.TERRACOTTA)
		return
	if password.length() < 6:
		PixelUI.show_toast(self, "A senha precisa ter 6 letras ou mais.", PixelUI.TERRACOTTA)
		return
	if password != _forgot_repeat.text:
		PixelUI.show_toast(self, "As duas senhas não são iguais.", PixelUI.TERRACOTTA)
		return
	_set_busy(true)
	var result: Dictionary = await ApiClient.reset_password(_forgot_email.text, code, password)
	_set_busy(false)
	if result.get("ok", false):
		_forgot_password.text = ""
		_forgot_repeat.text = ""
		_email_field.text = _forgot_email.text.strip_edges()
		_password_field.text = ""
		_show_mode("login")
		PixelUI.show_toast(self, "Senha trocada. Entre com a senha nova.", PixelUI.GREEN)
		return
	if int(result.get("status", 0)) == 400:
		PixelUI.show_toast(self, "Código errado ou vencido. Confira o e-mail ou peça outro código.", PixelUI.TERRACOTTA)
		return
	_show_error(result)


func _add_field(form: VBoxContainer, label_text: String, placeholder: String) -> LineEdit:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	form.add_child(box)
# Larger labels for mobile
	box.add_child(PixelUI.make_label(label_text, 20, COLOR_INK, false))
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	PixelUI.style_line_edit(field)
	box.add_child(field)
	return field


func _add_password(form: VBoxContainer, label_text: String, placeholder: String) -> LineEdit:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	form.add_child(box)
# Larger labels for mobile
	box.add_child(PixelUI.make_label(label_text, 20, COLOR_INK, false))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.secret = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	PixelUI.style_line_edit(field)
	row.add_child(field)
	var eye := PixelUI.make_button("", Vector2(52, 44))
	eye.size_flags_horizontal = Control.SIZE_SHRINK_END
	eye.tooltip_text = "Mostrar senha"
	var eye_icon := _put_icon(eye, ICON_EYE_OPEN, 26)
	eye.pressed.connect(func() -> void:
		field.secret = not field.secret
		eye_icon.texture = ICON_EYE_OPEN if field.secret else ICON_EYE_CLOSED
		eye.tooltip_text = "Mostrar senha" if field.secret else "Esconder senha"
	)
	row.add_child(eye)
	return field


## "login", "signup" or "forgot".
func _show_mode(mode: String) -> void:
	_signup_mode = mode == "signup"
	_login_form.visible = mode == "login"
	_signup_form.visible = mode == "signup"
	_forgot_form.visible = mode == "forgot"
	if mode == "signup":
		if _signup_email.text.is_empty():
			_signup_email.text = _email_field.text.strip_edges()
		_character_form.load_worlds()
	elif mode == "forgot":
		if _forgot_email.text.is_empty():
			_forgot_email.text = _email_field.text.strip_edges()
		_show_forgot_step(false)
	if _bottom_room != null:
		_bottom_room.custom_minimum_size = Vector2(0, 96 if _signup_mode else 0)
	if _scroll != null:
		_scroll.scroll_vertical = 0
	call_deferred("_update_responsive_layout")


## On a phone a finger drag that starts on the card, a field, a button or a
## vocation card has to reach the ScrollContainer, or the sign-up form can't
## be scrolled to "Iniciar jogo". Controls that stop pointer events are set to
## pass them on; they still get the tap first, and the ScrollContainer
## cancels a button's press once the drag turns into a scroll.
func _let_touch_drags_scroll(node: Node) -> void:
	if node is Control and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_let_touch_drags_scroll(child)


func _on_node_added(node: Node) -> void:
	if _content_box != null and node is Control and _content_box.is_ancestor_of(node):
		_let_touch_drags_scroll(node)


## Puts an icon in the middle of a button that has no text.
func _put_icon(btn: Button, texture: Texture2D, side: float) -> TextureRect:
	btn.text = ""
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	btn.add_child(holder)
	return icon


func _make_link_button(text_value: String, align: HorizontalAlignment) -> Button:
	var btn := Button.new()
	btn.text = text_value
	btn.flat = true
	btn.alignment = align
	btn.custom_minimum_size = Vector2(0, 36)
	_apply_font(btn, 16)
	btn.add_theme_color_override("font_color", PixelUI.GOLD)
	btn.add_theme_color_override("font_outline_color", Color("#140A10"))
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_color_override("font_hover_color", COLOR_TERRACOTTA)
	btn.add_theme_color_override("font_pressed_color", PixelUI.SELECTED)
	return btn


func _apply_font(ctrl: Control, font_size: int) -> void:
	if pixel_font != null:
		ctrl.add_theme_font_override("font", pixel_font)
	ctrl.add_theme_font_size_override("font_size", font_size)


func _update_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	if _laying_out:
		return
	_laying_out = true
	if _scroll != null and _center_holder != null:
		# Only the height: the scroll bar showing up changes the width, and
		# following it here would resize the scroll again without end.
		_center_holder.custom_minimum_size = Vector2(0.0, _scroll.size.y)

	# Two columns on the sign-up form when the window is landscape and wide.
	var landscape := viewport_size.x > viewport_size.y
	_two_columns = _signup_mode and landscape and viewport_size.x >= TWO_COLUMN_MIN_WIDTH
	if _signup_columns != null:
		_signup_columns.vertical = not _two_columns
		_signup_columns.add_theme_constant_override("separation", 28 if _two_columns else 10)
	if _character_form != null:
		_character_form.set_columns(4 if _two_columns else 2)
	if _card != null:
		var widest := max_card_width + (40.0 if _signup_mode else 0.0)
		if _two_columns:
			widest = TWO_COLUMN_CARD_WIDTH
		var target_w := clampf(viewport_size.x - 44.0, 260.0, widest)
		_card.custom_minimum_size.x = target_w
		if not _two_columns and _card.size.x > target_w + 1.0:
			# Back from two columns: let the card shrink to its new width.
			_card.reset_size()

	if _logo != null:
		var is_short := viewport_size.y < 600.0
		var logo_side := clampf(
			minf(viewport_size.x * 0.42, viewport_size.y * (0.16 if is_short else 0.22)),
			88.0,
			200.0
		)
		if _signup_mode:
			# The sign-up card is tall, so the logo gets smaller to keep it
			# clear of the title.
			logo_side *= 0.6
		_logo.custom_minimum_size = Vector2(logo_side * 1.15, logo_side * 0.85)
	_laying_out = false


func _submit_login() -> void:
	if _busy:
		return
	var email := _email_field.text.strip_edges()
	var password := _password_field.text
	_remember_login(email)
	if email.is_empty() or password.is_empty():
		PixelUI.show_toast(self, "Preencha e-mail e senha.", PixelUI.TERRACOTTA)
		return
	_set_busy(true)
	PixelUI.show_toast(self, "Conectando ao servidor...", PixelUI.PEACH)
	var result: Dictionary = await ApiClient.login(email, password)
	_set_busy(false)
	_after_auth(result)


## Creates the account and the first character on the server, then goes
## straight into the town with that character.
func _submit_register() -> void:
	if _busy:
		return
	var email := _signup_email.text.strip_edges()
	var password := _signup_password.text
	if not email.contains("@") or not email.contains("."):
		PixelUI.show_toast(self, "Digite um e-mail válido.", PixelUI.TERRACOTTA)
		return
	if password.length() < 6:
		PixelUI.show_toast(self, "A senha precisa ter 6 letras ou mais.", PixelUI.TERRACOTTA)
		return
	if password != _signup_repeat.text:
		PixelUI.show_toast(self, "As duas senhas não são iguais.", PixelUI.TERRACOTTA)
		return
	var problem: String = _character_form.problem()
	if not problem.is_empty():
		PixelUI.show_toast(self, problem, PixelUI.TERRACOTTA)
		return
	var class_id: String = _character_form.selected_class
	_remember_login(email)
	_set_busy(true)
	PixelUI.show_toast(self, "Criando sua conta...", PixelUI.PEACH)
	var result: Dictionary = await ApiClient.register(
		email, password, _character_form.character_name(), class_id, _character_form.server_id())
	if not result.get("ok", false):
		_set_busy(false)
		_show_error(result)
		return
	ClassManager.set_class(class_id)
	SaveManager.set_player_name(_character_form.character_name())
	var synced: Dictionary = await ApiClient.sync_active_player(class_id)
	_set_busy(false)
	_signup_password.text = ""
	_signup_repeat.text = ""
	if not synced.get("ok", false):
		# The account and the character exist now, so the player goes on to
		# the character list (already signed in) instead of staying here.
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
		return
	get_tree().root.set_meta("selected_character", {
		"name": _character_form.character_name(), "class_id": class_id, "level": 1,
	})
	get_tree().change_scene_to_file(HUB_SCENE)


func _after_auth(result: Dictionary) -> void:
	if result.get("ok", false):
		_password_field.text = ""
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
	else:
		_show_error(result)


func _show_error(result: Dictionary) -> void:
	var status := int(result.get("status", 0))
	var message := str(result.get("error", "Não foi possível entrar."))
	if status == 0:
		message = "Não foi possível falar com o servidor. Confira sua internet e tente de novo."
	elif status == 409:
		message = "Esse e-mail ou nome de personagem já está em uso."
	elif status == 401:
		message = "E-mail ou senha incorretos."
	elif status == 429:
		message = "Muitas tentativas. Espere alguns minutos e tente de novo."
	PixelUI.show_toast(self, message, PixelUI.TERRACOTTA)


func _set_busy(on: bool) -> void:
	_busy = on
	if _start_button != null:
		_start_button.disabled = on
	if _enter_button != null:
		_enter_button.disabled = on
	if _send_code_button != null:
		_send_code_button.disabled = on
	if _reset_button != null:
		_reset_button.disabled = on


func _remember_login(email: String) -> void:
	if _remember_me:
		SaveManager.set_last_email(email)
		SaveManager.set_remember_me(true)
	else:
		SaveManager.set_remember_me(false)


## In the browser, e-mail and number keyboards turn the field into an
## <input type="email"/"number">, which can't place the cursor; the engine then
## stops with an error on every tap. The plain keyboard works everywhere.
func _web_safe_keyboard(kind: LineEdit.VirtualKeyboardType) -> LineEdit.VirtualKeyboardType:
	if OS.has_feature("web"):
		return LineEdit.KEYBOARD_TYPE_DEFAULT
	return kind
