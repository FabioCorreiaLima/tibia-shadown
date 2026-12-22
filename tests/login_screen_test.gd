extends SceneTree
## The login card: one form at a time, what each form refuses before it asks
## the server, the messages for the server's errors and the shared "busy".
# Run: godot --headless --path . --script res://tests/login_screen_test.gd

var failures := 0
var said: Array[String] = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)


## The last message a form sent to the player.
func _last() -> String:
	return "" if said.is_empty() else said[-1]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Untyped: the forms use autoloads, which don't exist when this is compiled.
	var screen = load("res://ui/scenes/LoginScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var forms: Array = [screen.sign_in_form, screen.sign_up_form, screen.forgot_form]
	for form in forms:
		form.message.connect(func(text: String, _color: Color) -> void: said.append(text))

	_modes(screen, forms)
	_sign_in(screen.sign_in_form)
	_sign_up(screen.sign_up_form)
	_forgot(screen)
	_errors(screen.sign_in_form)
	await _layout(screen)

	print("LOGIN_SCREEN_TEST_PASSED" if failures == 0 else "LOGIN_SCREEN_TEST_FAILED (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _modes(screen, forms: Array) -> void:
	_check(forms[0].visible and not forms[1].visible and not forms[2].visible, "abre no Entrar")
	forms[0].email_field.text = " ana@example.com "
	forms[0].mode_requested.emit("forgot")
	_check(forms[2].visible and not forms[0].visible, "vai para a senha esquecida")
	_check(forms[2].email_field.text == "ana@example.com", "leva o e-mail digitado")
	forms[2].email_field.text = "outra@example.com"
	forms[2].mode_requested.emit("login")
	forms[0].mode_requested.emit("forgot")
	_check(forms[2].email_field.text == "outra@example.com", "não troca um e-mail já digitado")
	screen.show_mode("login")

	screen._set_busy(true)
	for form in forms:
		_check(form.busy and form._submit_buttons.all(func(b: Button) -> bool: return b.disabled), "um pedido para os três formulários")
	screen._set_busy(false)
	_check(forms.all(func(f) -> bool: return not f.busy), "e libera os três")


func _sign_in(form) -> void:
	form.email_field.text = ""
	form.password_field.text = "segredo"
	form.submit()
	_check(_last() == "Preencha e-mail e senha.", "Entrar pede os dois campos")
	_check(not form.busy, "sem pedido ao servidor")


func _sign_up(form) -> void:
	form.email_field.text = "sem-arroba"
	form.submit()
	_check(_last() == "Digite um e-mail válido.", "cadastro confere o e-mail")
	form.email_field.text = "ana@example.com"
	form.password_field.text = "123"
	form.submit()
	_check(_last() == "A senha precisa ter 6 letras ou mais.", "cadastro confere o tamanho da senha")
	form.password_field.text = "senha123"
	form.repeat_field.text = "senha124"
	form.submit()
	_check(_last() == "As duas senhas não são iguais.", "cadastro confere a repetição")
	form.repeat_field.text = "senha123"
	form.character_form.name_field.text = ""
	form.submit()
	_check(_last() == form.character_form.problem() and not _last().is_empty(), "cadastro confere o personagem")
	_check(not form.busy, "nada foi enviado")


func _forgot(screen) -> void:
	var form = screen.forgot_form
	form.open("")
	_check(form._ask_box.visible and not form._code_box.visible, "primeiro o e-mail")
	form.email_field.text = "ana"
	form.send_code()
	_check(_last() == "Digite um e-mail válido.", "código só para e-mail válido")
	form.show_step(true)
	_check(form._code_box.visible and not form._ask_box.visible, "depois o código")
	form.code_field.text = "12a456"
	form.change_password()
	_check(_last() == "O código tem 6 números.", "o código é de números")
	form.code_field.text = "123456"
	form.password_field.text = "nova123"
	form.repeat_field.text = "nova12"
	form.change_password()
	_check(_last() == "As duas senhas não são iguais.", "a senha nova é repetida")
	form.password_changed.emit("ana@example.com")
	_check(screen.sign_in_form.visible and screen.sign_in_form.email_field.text == "ana@example.com", "senha trocada volta para o Entrar")
	_check(screen.sign_in_form.password_field.text.is_empty(), "com a senha em branco")


func _errors(form) -> void:
	_check(form.error_text({"status": 401, "error": "Wrong"}) == "E-mail ou senha incorretos.", "erro 401")
	_check(form.error_text({}).begins_with("Não foi possível falar com o servidor"), "sem resposta")
	_check(form.error_text({"status": 500, "error": "Falhou"}) == "Falhou", "outro erro: o texto do servidor")


func _layout(screen) -> void:
	screen.show_mode("signup")
	root.size = Vector2i(1200, 700)
	await process_frame
	await process_frame
	_check(not screen.sign_up_form._columns.vertical, "tela larga: duas colunas")
	root.size = Vector2i(430, 900)
	await process_frame
	await process_frame
	_check(screen.sign_up_form._columns.vertical, "celular: uma coluna")
