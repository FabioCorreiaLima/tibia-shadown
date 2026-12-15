extends Control

const CHARACTER_SELECT_SCENE := "res://ui/scenes/CharacterSelectScreen.tscn"
const DEFAULT_LOGIN_LOGO: Texture2D = preload("res://ui/art/images/logo_tibia.png")
const FACEBOOK_LOGO: Texture2D = preload("res://ui/art/fonts_pack/uı-logos/uı-logos/u211.png")
const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

const COLOR_PEACH := PixelUI.PEACH
const COLOR_INK := PixelUI.INK
const COLOR_TERRACOTTA := PixelUI.TERRACOTTA
const COLOR_LINE := Color("#A8843E")

signal login_submitted(email: String, password: String)
signal create_account_pressed(email: String, password: String, class_id: String)
signal forgot_password_pressed
signal social_login_pressed(provider: String)

@onready var class_manager: Node = get_node_or_null("/root/ClassManager")
var _selected_class_id: String = "knight"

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

	# Card principal de login
	_card = PixelUI.make_panel(COLOR_PEACH, Vector2(300, 0), COLOR_INK, panel_frame_art)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_box.add_child(_card)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)
	_card.add_child(form)

	var title := PixelUI.make_label("Início da jornada", 24, PixelUI.GOLD, true)
	form.add_child(title)

	var subtitle := PixelUI.make_label("Entre para continuar sua aventura", 13, PixelUI.MUTED_TEXT, true)
	form.add_child(subtitle)

	# E-mail
	var email_box := VBoxContainer.new()
	email_box.add_theme_constant_override("separation", 4)
	form.add_child(email_box)
	email_box.add_child(PixelUI.make_label("E-mail", 15, COLOR_INK, false))
	_email_field = LineEdit.new()
	_email_field.placeholder_text = "seu@email.com"
	_email_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	PixelUI.style_line_edit(_email_field)
	_email_field.text_submitted.connect(func(_txt: String) -> void: _password_field.grab_focus())
	_remember_me = SaveManager.get_remember_me()
	if _remember_me and not SaveManager.get_last_email().is_empty():
		_email_field.text = SaveManager.get_last_email()
	email_box.add_child(_email_field)

	# Senha
	var password_box := VBoxContainer.new()
	password_box.add_theme_constant_override("separation", 4)
	form.add_child(password_box)
	password_box.add_child(PixelUI.make_label("Senha", 15, COLOR_INK, false))

	var password_row := HBoxContainer.new()
	password_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	password_row.add_theme_constant_override("separation", 6)
	password_box.add_child(password_row)

	_password_field = LineEdit.new()
	_password_field.placeholder_text = "Sua senha"
	_password_field.secret = true
	PixelUI.style_line_edit(_password_field)
	_password_field.text_submitted.connect(func(_txt: String) -> void: _submit_login())
	password_row.add_child(_password_field)

	var visibility_button := PixelUI.make_button("Ver", Vector2(56, 44))
	visibility_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	visibility_button.add_theme_font_size_override("font_size", 13)
	visibility_button.pressed.connect(_toggle_password_visibility.bind(visibility_button))
	password_row.add_child(visibility_button)

	# Lembrar-me + Esqueceu a senha
	var options_row := HBoxContainer.new()
	options_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_row.add_theme_constant_override("separation", 6)
	form.add_child(options_row)

	var remember_check := CheckButton.new()
	remember_check.text = "Lembrar-me"
	remember_check.button_pressed = _remember_me
	remember_check.toggled.connect(func(pressed: bool) -> void: _remember_me = pressed)
	_apply_font(remember_check, 13)
	remember_check.add_theme_color_override("font_color", COLOR_INK)
	remember_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_row.add_child(remember_check)

	var forgot_link := _make_link_button("Esqueceu a senha?", HORIZONTAL_ALIGNMENT_RIGHT)
	forgot_link.size_flags_horizontal = Control.SIZE_SHRINK_END
	forgot_link.pressed.connect(func() -> void:
		forgot_password_pressed.emit()
		PixelUI.show_toast(self, "Recuperação de senha em breve.", PixelUI.GOLD)
	)
	options_row.add_child(forgot_link)

	# Seleção de vocação para cadastro
	var vocation_container := VBoxContainer.new()
	vocation_container.add_theme_constant_override("separation", 6)
	vocation_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(vocation_container)

	var vocation_label := PixelUI.make_label("Escolha sua classe inicial", 15, COLOR_INK, false)
	vocation_container.add_child(vocation_label)

	var vocation_hbox := HBoxContainer.new()
	vocation_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vocation_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vocation_hbox.add_theme_constant_override("separation", 8)
	vocation_container.add_child(vocation_hbox)

	var class_ids := ["knight", "paladin", "sorcerer", "druid"]
	var vocation_titles := ["Knight", "Paladin", "Sorcerer", "Druid"]
	var vocation_buttons: Array[Button] = []

	for i in range(class_ids.size()):
		var btn := PixelUI.make_button(vocation_titles[i], Vector2(80, 34))
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(func(): _select_vocation(class_ids[i]))
		vocation_buttons.append(btn)
		vocation_hbox.add_child(btn)

	# Destacar a classe selecionada por padrão
	_select_vocation(_selected_class_id)

	# Ações principais
	var enter_button := PixelUI.make_button("Entrar", Vector2(0, 48), true)
	enter_button.pressed.connect(_submit_login)
	form.add_child(enter_button)

	var create_button := PixelUI.make_button("Criar conta", Vector2(0, 42))
	create_button.pressed.connect(func() -> void:
		create_account_pressed.emit(_email_field.text.strip_edges(), _password_field.text, _selected_class_id)
		_submit_register(_selected_class_id)
	)
	form.add_child(create_button)

	# Social login
	var social_title := PixelUI.make_label("Ou entrar com", 13, PixelUI.MUTED_TEXT, true)
	form.add_child(social_title)

	var social_row := HBoxContainer.new()
	social_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	social_row.alignment = BoxContainer.ALIGNMENT_CENTER
	social_row.add_theme_constant_override("separation", 10)
	form.add_child(social_row)

	for provider in ["Google", "Facebook", "X"]:
		var mark := "G" if provider == "Google" else ("f" if provider == "Facebook" else "X")
		var social_btn := PixelUI.make_button(mark, Vector2(44, 40))
		PixelUI.skin_button(social_btn, "navy")
		social_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		social_btn.tooltip_text = "Entrar com %s" % provider
		social_btn.pressed.connect(func() -> void:
			social_login_pressed.emit(provider)
			PixelUI.show_toast(self, "Login com %s em desenvolvimento." % provider, PixelUI.BLUE)
		)
		if provider == "Facebook":
			social_btn.text = ""
			var icon_center := CenterContainer.new()
			icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var facebook_icon := TextureRect.new()
			facebook_icon.texture = FACEBOOK_LOGO
			facebook_icon.custom_minimum_size = Vector2(20, 20)
			facebook_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			facebook_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			facebook_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_center.add_child(facebook_icon)
			social_btn.add_child(icon_center)
		social_row.add_child(social_btn)

	# Rodapé de versão
	var version := PixelUI.make_label("v1.7.1", 12, PixelUI.LIGHT_TEXT, false)
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_vbox.add_child(version)


func _make_link_button(text_value: String, align: HorizontalAlignment) -> Button:
	var btn := Button.new()
	btn.text = text_value
	btn.flat = true
	btn.alignment = align
	btn.custom_minimum_size = Vector2(0, 32)
	_apply_font(btn, 13)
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

	if _scroll != null and _center_holder != null:
		_center_holder.custom_minimum_size = Vector2(_scroll.size.x, _scroll.size.y)

	if _card != null:
		var target_w := clampf(viewport_size.x - 36.0, 260.0, max_card_width)
		_card.custom_minimum_size.x = target_w

	if _logo != null:
		var is_short := viewport_size.y < 600.0
		var logo_side := clampf(
			minf(viewport_size.x * 0.42, viewport_size.y * (0.16 if is_short else 0.22)),
			88.0,
			200.0
		)
		_logo.custom_minimum_size = Vector2(logo_side * 1.15, logo_side * 0.85)


func _select_vocation(class_id: String) -> void:
	_selected_class_id = class_id
	# Atualizar visual dos botões de vocação
	for child in get_node("SafeArea/ScrollContainer/CenterContainer/ContentBox/Card/Form/VocationContainer/VocationHBox").get_children():
		if child is Button:
			var is_selected := child.text == _get_vocation_title(class_id)
			child.add_theme_color_override("font_color", PixelUI.GOLD if is_selected else COLOR_INK)
			child.add_theme_font_size_override("font_size", 16 if is_selected else 14)

func _get_vocation_title(class_id: String) -> String:
	var titles := {"knight": "Knight", "paladin": "Paladin", "sorcerer": "Sorcerer", "druid": "Druid"}
	return titles.get(class_id, class_id.capitalize())

func _toggle_password_visibility(button: Button) -> void:
	_password_field.secret = not _password_field.secret
	button.text = "Ver" if _password_field.secret else "Ocult."


func _submit_login() -> void:
	if _busy:
		return
	var email := _email_field.text.strip_edges()
	var password := _password_field.text
	login_submitted.emit(email, password)
	_remember_login(email)
	if email.is_empty() or password.is_empty():
		PixelUI.show_toast(self, "Preencha e-mail e senha.", PixelUI.TERRACOTTA)
		return
	_busy = true
	PixelUI.show_toast(self, "Conectando ao servidor...", PixelUI.PEACH)
	var result: Dictionary = await ApiClient.login(email, password)
	_busy = false
	_after_auth(result)


## Creates the account on the server with the e-mail and password typed in.
func _submit_register(class_id: String = "knight") -> void:
	if _busy:
		return
	var email := _email_field.text.strip_edges()
	var password := _password_field.text
	if not email.contains("@") or password.length() < 6:
		PixelUI.show_toast(self, "Para criar a conta, digite um e-mail e uma senha com 6 letras ou mais.", PixelUI.TERRACOTTA)
		return
	var display_name := SaveManager.get_player_name()
	if display_name.strip_edges().length() < 2:
		display_name = email.get_slice("@", 0)
	_remember_login(email)
	_busy = true
	PixelUI.show_toast(self, "Criando sua conta...", PixelUI.PEACH)
	var result: Dictionary = await ApiClient.register(email, password, display_name, class_id)
	_busy = false
	_after_auth(result)


func _after_auth(result: Dictionary) -> void:
	if result.get("ok", false):
		_password_field.text = ""
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
	elif int(result.get("status", 0)) == 0:
		# No server: keep the old offline flow with the local save.
		PixelUI.show_toast(self, "Servidor fora do ar. Jogando offline.", PixelUI.GOLD)
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
	else:
		PixelUI.show_toast(self, str(result.get("error", "Não foi possível entrar.")), PixelUI.TERRACOTTA)


func _remember_login(email: String) -> void:
	if _remember_me:
		SaveManager.set_last_email(email)
		SaveManager.set_remember_me(true)
	else:
		SaveManager.set_remember_me(false)
