class_name SignUpForm
extends LoginForm
## "Criar conta": the account and its first character in one go.

## The data is right and is on its way to the server.
signal submitted(email: String)
## The account exists. `character` is what the town needs to know about the
## first character, or empty when its save could not be read.
signal registered(character: Dictionary)

const CharacterForm = preload("res://ui/scripts/character_form.gd")

var email_field: LineEdit
var password_field: LineEdit
var repeat_field: LineEdit
var character_form: CharacterForm
## Account fields and character side by side on a wide landscape window, one
## above the other on a phone.
var _columns: BoxContainer


func _build() -> void:
	add_title("Comece sua jornada", "Crie sua conta e seu primeiro personagem")
	_columns = BoxContainer.new()
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_columns)
	character_form = CharacterForm.new()
	_columns.add_child(_build_account_column())
	var character_column := make_column()
	character_column.add_child(make_titled_line("Crie seu personagem"))
	character_column.add_child(character_form)
	_columns.add_child(character_column)
	set_two_columns(false)

	add_submit(self, "Iniciar jogo", submit)
	add_child(make_link("Já tenho conta? Entrar", HORIZONTAL_ALIGNMENT_CENTER,
		func() -> void: mode_requested.emit("login")))


func _build_account_column() -> VBoxContainer:
	var column := make_column()
	email_field = add_email(column)
	password_field = add_password(column, "Senha", "%d letras ou mais" % MIN_PASSWORD)
	repeat_field = add_password(column, "Repita a senha", "Digite a senha de novo")
	chain([email_field, password_field, repeat_field, character_form.name_field])
	return column


func set_two_columns(on: bool) -> void:
	_columns.vertical = not on
	_columns.add_theme_constant_override("separation", 28 if on else 10)
	character_form.set_columns(4 if on else 2)


func open(email: String) -> void:
	if email_field.text.is_empty():
		email_field.text = email
	character_form.load_worlds()


## The first thing wrong with what was typed, or empty.
func problem() -> String:
	var found := email_problem(email_field.text)
	if found.is_empty():
		found = password_problem(password_field.text, repeat_field.text)
	return character_form.problem() if found.is_empty() else found


## Creates the account and the first character on the server and loads its save.
func submit() -> void:
	if busy:
		return
	var wrong := problem()
	if not wrong.is_empty():
		warn(wrong)
		return
	var email := email_field.text.strip_edges()
	var class_id: String = character_form.selected_class
	var hero: String = character_form.character_name()
	submitted.emit(email)
	busy_changed.emit(true)
	message.emit("Criando sua conta...", PixelUI.LIGHT_TEXT)
	var result: Dictionary = await ApiClient.account.register(
		email, password_field.text, hero, class_id, character_form.server_id(), SaveManager.get_remember_me())
	if not result.get("ok", false):
		busy_changed.emit(false)
		show_error(result)
		return
	ClassManager.set_class(class_id)
	SaveManager.set_player_name(hero)
	var synced: Dictionary = await ApiClient.character.sync(class_id)
	busy_changed.emit(false)
	password_field.text = ""
	repeat_field.text = ""
	registered.emit({"name": hero, "class_id": class_id, "level": 1} if synced.get("ok", false) else {})
