class_name SignInForm
extends LoginForm
## "Entrar": e-mail, password, "Continuar conectado" and the ways to the other forms.

## The server accepted the e-mail and the password.
signal signed_in

const SOCIAL_ICONS := {
	"Google": preload("res://ui/art/icons/google.png"),
	"Facebook": preload("res://ui/art/icons/facebook.png"),
	"X": preload("res://ui/art/icons/x.png"),
}

var email_field: LineEdit
var password_field: LineEdit
var _remember_me := false


func _build() -> void:
	add_title("Início da jornada", "Entre para continuar sua aventura")
	email_field = add_email(self)
	_remember_me = SaveManager.get_remember_me()
	if _remember_me and not SaveManager.get_last_email().is_empty():
		email_field.text = SaveManager.get_last_email()
	password_field = add_password(self, "Senha", "Sua senha")
	chain([email_field, password_field])
	password_field.text_submitted.connect(func(_text: String) -> void: submit())

	add_child(_build_options())
	add_submit(self, "Entrar", submit)
	var create_button := PixelUI.make_button("Criar conta", Vector2(0, 42))
	create_button.pressed.connect(func() -> void: mode_requested.emit("signup"))
	add_child(create_button)
	add_child(PixelUI.make_label("Ou entrar com", 13, PixelUI.MUTED_TEXT, true))
	add_child(_build_social_row())


## "Continuar conectado" and "Esqueceu a senha?".
func _build_options() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var remember_check := CheckBox.new()
	FantasySkin.apply_check_box(remember_check)
	remember_check.text = "Continuar conectado"
	remember_check.tooltip_text = "Entra sozinho neste aparelho. Não marque em aparelho dos outros."
	remember_check.button_pressed = _remember_me
	remember_check.toggled.connect(func(pressed: bool) -> void: _remember_me = pressed)
	remember_check.add_theme_font_size_override("font_size", 18)
	remember_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(remember_check)
	var forgot_link := make_link("Esqueceu a senha?", HORIZONTAL_ALIGNMENT_RIGHT,
		func() -> void: mode_requested.emit("forgot"))
	forgot_link.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(forgot_link)
	return row


func _build_social_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for provider: String in SOCIAL_ICONS:
		var button := PixelUI.make_button("", Vector2(48, 42))
		PixelUI.skin_button(button, "navy")
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = "Entrar com %s" % provider
		button.pressed.connect(func() -> void:
			message.emit("Login com %s em desenvolvimento." % provider, PixelUI.BLUE)
		)
		put_icon(button, SOCIAL_ICONS[provider], 24)
		row.add_child(button)
	return row


func submit() -> void:
	if busy:
		return
	var email := email_field.text.strip_edges()
	remember(email)
	if email.is_empty() or password_field.text.is_empty():
		warn("Preencha e-mail e senha.")
		return
	busy_changed.emit(true)
	message.emit("Conectando ao servidor...", PixelUI.LIGHT_TEXT)
	var result: Dictionary = await ApiClient.account.login(email, password_field.text, _remember_me)
	busy_changed.emit(false)
	if not result.get("ok", false):
		show_error(result)
		return
	password_field.text = ""
	signed_in.emit()


## Keeps the e-mail for the next visit, if "Continuar conectado" is on.
func remember(email: String) -> void:
	if _remember_me:
		SaveManager.set_last_email(email)
	SaveManager.set_remember_me(_remember_me)


## Back from a password change: the e-mail filled in, the password to be typed.
func fill_email(email: String) -> void:
	email_field.text = email
	password_field.text = ""
