extends Control

const CHARACTER_SELECT_SCENE := "res://scenes/ui/CharacterSelectScreen.tscn"
const DEFAULT_LOGIN_BACKGROUND: Texture2D = preload("res://assets/image/image_login.jpg")
const DEFAULT_LOGIN_LOGO: Texture2D = preload("res://assets/image/logo_tibia.png")
const FACEBOOK_LOGO: Texture2D = preload("res://assets/image/uı-fonts/uı-logos/uı-logos/u211.png")
const DragonHudButtons = preload("res://scripts/ui/dragon_hud_buttons.gd")

const COLOR_PEACH := Color("#F7C59F")
const COLOR_INK := Color("#402630")
const COLOR_TERRACOTTA := Color("#B06161")
const COLOR_TERRACOTTA_HOVER := Color("#C77870")
const COLOR_TERRACOTTA_PRESSED := Color("#985D62")
const COLOR_LINE := Color("#68414A")
const COLOR_LIGHT_TEXT := Color("#FFF0D7")

signal login_submitted(email: String, password: String)
signal create_account_pressed
signal forgot_password_pressed
signal social_login_pressed(provider: String)

@export var background_art: Texture2D
@export var logo_art: Texture2D
@export var pixel_font: Font
@export var panel_frame_art: Texture2D
@export var max_card_width: float = 350.0

var _email_field: LineEdit
var _password_field: LineEdit
var _card: PanelContainer
var _logo: TextureRect
var _remember_me: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_ui()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()

func _build_background() -> void:
	var bg_tex: Texture2D = background_art if background_art != null else DEFAULT_LOGIN_BACKGROUND
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.name = "BackgroundArt"
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	else:
		var fallback := ColorRect.new()
		fallback.name = "BackgroundFallback"
		fallback.color = Color("#28313E")
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fallback)

func _build_ui() -> void:
	var outer_margin := MarginContainer.new()
	outer_margin.name = "OuterMargin"
	outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 16)
	outer_margin.add_theme_constant_override("margin_right", 16)
	outer_margin.add_theme_constant_override("margin_top", 12)
	outer_margin.add_theme_constant_override("margin_bottom", 12)
	add_child(outer_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 4)
	outer_margin.add_child(root_vbox)

	# Logo maior e colada no fluxo do card, sem sobra de espaço
	var chosen_logo: Texture2D = logo_art if logo_art != null else DEFAULT_LOGIN_LOGO
	_logo = TextureRect.new()
	_logo.texture = chosen_logo
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(185, 165)
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root_vbox.add_child(_logo)

	# Área rolável para telas curtas e teclado mobile
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	var top_align_box := VBoxContainer.new()
	top_align_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_align_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_align_box.add_theme_constant_override("separation", 0)
	scroll.add_child(top_align_box)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_align_box.add_child(center)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_card_style(_card)
	center.add_child(_card)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 8)
	_card.add_child(form)

	var title := _make_label("Início da jornada", 22, COLOR_INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(title)

	# Email
	form.add_child(_make_label("Email", 15, COLOR_INK, false))
	_email_field = LineEdit.new()
	_email_field.placeholder_text = "seu@email.com"
	_email_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_email_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_email_field.custom_minimum_size = Vector2(0, 34)
	_email_field.text_submitted.connect(func(_txt: String) -> void: _password_field.grab_focus())
	_apply_underline_style(_email_field)
	if SaveManager.get_remember_me() and not SaveManager.get_last_email().is_empty():
		_email_field.text = SaveManager.get_last_email()
	form.add_child(_email_field)

	# Senha + botão mostrar/ocultar
	form.add_child(_make_label("Senha", 15, COLOR_INK, false))
	var password_row := HBoxContainer.new()
	password_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	password_row.add_theme_constant_override("separation", 6)
	form.add_child(password_row)

	_password_field = LineEdit.new()
	_password_field.placeholder_text = "Sua senha"
	_password_field.secret = true
	_password_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_password_field.custom_minimum_size = Vector2(0, 34)
	_password_field.text_submitted.connect(func(_txt: String) -> void: _submit_login())
	_apply_underline_style(_password_field)
	password_row.add_child(_password_field)

	var visibility_button := _make_button("◉", Vector2(36, 34), 15)
	visibility_button.pressed.connect(_toggle_password_visibility.bind(visibility_button))
	password_row.add_child(visibility_button)

	# Lembrar-me
	var remember_row := HBoxContainer.new()
	remember_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remember_row.add_theme_constant_override("separation", 8)
	form.add_child(remember_row)

	var remember_check := CheckButton.new()
	remember_check.text = "Lembrar-me"
	remember_check.toggled.connect(func(pressed: bool) -> void: _remember_me = pressed)
	_apply_font(remember_check, 13)
	remember_check.add_theme_color_override("font_color", COLOR_INK)
	remember_row.add_child(remember_check)

	# Links Criar conta / Esqueceu a senha
	var links := HBoxContainer.new()
	links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.add_theme_constant_override("separation", 6)
	form.add_child(links)

	var create_link := _make_link_button("Criar conta", HORIZONTAL_ALIGNMENT_LEFT)
	create_link.pressed.connect(func() -> void: create_account_pressed.emit())
	links.add_child(create_link)

	var forgot_link := _make_link_button("Esqueceu a senha?", HORIZONTAL_ALIGNMENT_RIGHT)
	forgot_link.pressed.connect(func() -> void: forgot_password_pressed.emit())
	links.add_child(forgot_link)

	# Botão Entrar
	var enter_button := _make_button("Entrar", Vector2(144, 42), 18)
	enter_button.pressed.connect(_submit_login)
	form.add_child(enter_button)

	# Social login
	var social_title := _make_label("Entrar com", 14, COLOR_INK, true)
	social_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(social_title)

	var social_row := HBoxContainer.new()
	social_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	social_row.alignment = BoxContainer.ALIGNMENT_CENTER
	social_row.add_theme_constant_override("separation", 10)
	form.add_child(social_row)

	for provider in ["Google", "Facebook", "X"]:
		var mark := "G" if provider == "Google" else ("f" if provider == "Facebook" else "X")
		var social_btn := _make_button(mark, Vector2(38, 38), 16)
		social_btn.pressed.connect(func() -> void: social_login_pressed.emit(provider))
		if provider == "Facebook":
			social_btn.text = ""
			var icon_center := CenterContainer.new()
			icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var facebook_icon := TextureRect.new()
			facebook_icon.texture = FACEBOOK_LOGO
			facebook_icon.custom_minimum_size = Vector2(22, 22)
			facebook_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			facebook_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			facebook_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_center.add_child(facebook_icon)
			social_btn.add_child(icon_center)
		social_row.add_child(social_btn)

	# Versão no rodapé
	var version := _make_label("v1.7.1", 12, COLOR_PEACH, false)
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_vbox.add_child(version)

func _apply_card_style(panel: PanelContainer) -> void:
	if panel_frame_art != null:
		var empty_style := StyleBoxEmpty.new()
		empty_style.content_margin_left = 18.0
		empty_style.content_margin_top = 18.0
		empty_style.content_margin_right = 18.0
		empty_style.content_margin_bottom = 18.0
		panel.add_theme_stylebox_override("panel", empty_style)
		var frame := NinePatchRect.new()
		frame.texture = panel_frame_art
		frame.patch_margin_left = 16
		frame.patch_margin_top = 16
		frame.patch_margin_right = 16
		frame.patch_margin_bottom = 16
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_child(frame)
		return

	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PEACH
	style.border_color = COLOR_INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16.0
	style.content_margin_top = 14.0
	style.content_margin_right = 16.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)

func _apply_underline_style(field: LineEdit) -> void:
	_apply_font(field, 16)
	field.add_theme_color_override("font_color", COLOR_INK)
	field.add_theme_color_override("font_placeholder_color", Color(0.35, 0.24, 0.20, 0.65))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_width_left = 0
	normal.border_width_top = 0
	normal.border_width_right = 0
	normal.border_width_bottom = 2
	normal.border_color = COLOR_LINE
	normal.content_margin_left = 2.0
	normal.content_margin_right = 2.0
	normal.content_margin_top = 2.0
	normal.content_margin_bottom = 2.0

	var focused := normal.duplicate() as StyleBoxFlat
	focused.border_color = COLOR_INK

	field.add_theme_stylebox_override("normal", normal)
	field.add_theme_stylebox_override("focus", focused)

func _make_label(text_value: String, font_size: int, color: Color, bold_outline: bool) -> Label:
	var lbl := Label.new()
	lbl.text = text_value
	_apply_font(lbl, font_size)
	lbl.add_theme_color_override("font_color", color)
	if bold_outline:
		lbl.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.25))
		lbl.add_theme_constant_override("outline_size", 1)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl

func _make_button(text_value: String, btn_size: Vector2, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = text_value
	btn.custom_minimum_size = btn_size
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_font(btn, font_size)
	btn.add_theme_color_override("font_color", COLOR_LIGHT_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#FFE29A"))
	btn.add_theme_stylebox_override("normal", _button_style(COLOR_TERRACOTTA, COLOR_INK))
	btn.add_theme_stylebox_override("hover", _button_style(COLOR_TERRACOTTA_HOVER, COLOR_INK))
	btn.add_theme_stylebox_override("pressed", _button_style(COLOR_TERRACOTTA_PRESSED, COLOR_INK))
	DragonHudButtons.apply_if_available(btn, text_value)
	return btn

func _make_link_button(text_value: String, align: HorizontalAlignment) -> Button:
	var btn := Button.new()
	btn.text = text_value
	btn.flat = true
	btn.alignment = align
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 32)
	_apply_font(btn, 14)
	btn.add_theme_color_override("font_color", COLOR_INK)
	btn.add_theme_color_override("font_hover_color", COLOR_TERRACOTTA)
	return btn

func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8.0
	style.content_margin_top = 4.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 4.0
	return style

func _apply_font(ctrl: Control, font_size: int) -> void:
	if pixel_font != null:
		ctrl.add_theme_font_override("font", pixel_font)
	ctrl.add_theme_font_size_override("font_size", font_size)

func _update_responsive_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if _card != null:
		var target_w := clampf(viewport_size.x - 44.0, 220.0, max_card_width)
		_card.custom_minimum_size.x = target_w

	if _logo != null:
		var logo_side := clampf(minf(viewport_size.x * 0.48, viewport_size.y * 0.24), 145.0, 220.0)
		_logo.custom_minimum_size = Vector2(logo_side, logo_side * 0.90)

func _toggle_password_visibility(button: Button) -> void:
	_password_field.secret = not _password_field.secret
	button.text = "◉" if _password_field.secret else "◎"

func _submit_login() -> void:
	login_submitted.emit(_email_field.text.strip_edges(), _password_field.text)
	if _remember_me:
		SaveManager.set_last_email(_email_field.text.strip_edges())
		SaveManager.set_remember_me(true)
	else:
		SaveManager.set_remember_me(false)
	get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
