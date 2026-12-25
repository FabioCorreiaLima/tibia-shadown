class_name ForgotPasswordForm
extends LoginForm
## "Esqueci a senha": first the e-mail, then the code that arrives there and
## the new password.

signal password_changed(email: String)

const ICON_BACK: Texture2D = preload("res://ui/art/icons/back.png")
const CODE_LENGTH := 6

var email_field: LineEdit
var code_field: LineEdit
var password_field: LineEdit
var repeat_field: LineEdit
var _info: Label
var _ask_box: VBoxContainer
var _code_box: VBoxContainer


func _build() -> void:
	add_title("Recuperar senha")
	_info = PixelUI.make_label("", 18, PixelUI.MUTED_TEXT, true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	_ask_box = _build_ask_box()
	add_child(_ask_box)
	_code_box = _build_code_box()
	add_child(_code_box)

	var back_link := make_link("Voltar para Entrar", HORIZONTAL_ALIGNMENT_CENTER,
		func() -> void: mode_requested.emit("login"))
	back_link.icon = ICON_BACK
	back_link.expand_icon = false
	back_link.add_theme_constant_override("icon_max_width", 18)
	# Shrunk to its text so the arrow sits right next to the words.
	back_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(back_link)


func _build_ask_box() -> VBoxContainer:
	var box := make_column()
	email_field = add_email(box, "E-mail da conta")
	email_field.text_submitted.connect(func(_text: String) -> void: send_code())
	add_submit(box, "Enviar código", send_code)
	return box


func _build_code_box() -> VBoxContainer:
	var box := make_column()
	code_field = add_field(box, "Código", "%d números" % CODE_LENGTH)
	code_field.max_length = CODE_LENGTH
	code_field.virtual_keyboard_type = web_safe_keyboard(LineEdit.KEYBOARD_TYPE_NUMBER)
	password_field = add_password(box, "Nova senha", "%d letras ou mais" % MIN_PASSWORD)
	repeat_field = add_password(box, "Repita a nova senha", "Digite a senha de novo")
	chain([code_field, password_field, repeat_field])
	repeat_field.text_submitted.connect(func(_text: String) -> void: change_password())
	add_submit(box, "Trocar senha", change_password)
	box.add_child(make_link("Não chegou? Enviar outro código", HORIZONTAL_ALIGNMENT_CENTER,
		func() -> void: show_step(false)))
	return box


func open(email: String) -> void:
	if email_field.text.is_empty():
		email_field.text = email
	show_step(false)


func show_step(code_step: bool) -> void:
	_ask_box.visible = not code_step
	_code_box.visible = code_step
	if code_step:
		_info.text = "Se %s tiver uma conta, o código chega em alguns minutos. Ele vale por 30 minutos. Confira também a caixa de spam." % email_field.text.strip_edges()
	else:
		_info.text = "Digite o e-mail da sua conta e enviaremos um código de %d números para criar uma senha nova." % CODE_LENGTH
	layout_changed.emit()


func send_code() -> void:
	if busy:
		return
	var email := email_field.text.strip_edges()
	var wrong := email_problem(email)
	if not wrong.is_empty():
		warn(wrong)
		return
	busy_changed.emit(true)
	message.emit("Enviando o código...", PixelUI.LIGHT_TEXT)
	var result: Dictionary = await ApiClient.account.forgot_password(email)
	busy_changed.emit(false)
	if result.get("ok", false):
		code_field.text = ""
		show_step(true)
		code_field.grab_focus()
	elif int(result.get("status", 0)) == 503:
		warn("A recuperação de senha ainda não está ligada no servidor.")
	else:
		show_error(result)


## The first thing wrong with the code or the new password, or empty.
func problem() -> String:
	var code := code_field.text.strip_edges()
	if code.length() != CODE_LENGTH or not code.is_valid_int():
		return "O código tem %d números." % CODE_LENGTH
	return password_problem(password_field.text, repeat_field.text)


func change_password() -> void:
	if busy:
		return
	var wrong := problem()
	if not wrong.is_empty():
		warn(wrong)
		return
	busy_changed.emit(true)
	var result: Dictionary = await ApiClient.account.reset_password(
		email_field.text, code_field.text.strip_edges(), password_field.text)
	busy_changed.emit(false)
	if result.get("ok", false):
		password_field.text = ""
		repeat_field.text = ""
		password_changed.emit(email_field.text.strip_edges())
	elif int(result.get("status", 0)) == 400:
		warn("Código errado ou vencido. Confira o e-mail ou peça outro código.")
	else:
		show_error(result)
