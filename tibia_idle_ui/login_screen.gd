class_name LoginScreen
extends Control
## Tela de login e cadastro.

signal logged_in

var user_edit: LineEdit
var pass_edit: LineEdit
var msg: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(UI.W, UI.H)
	UI.rect(self, Rect2(0, 0, UI.W, 1000), UI.C_SKY)
	UI.rect(self, Rect2(0, 1000, UI.W, 1400), UI.C_FOREST)

	UI.label(self, "Tibia Idle", Rect2(60, 480, 960, 130), 110, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 8)
	UI.label(self, "Entre ou crie uma conta", Rect2(60, 620, 960, 60), 40, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)

	UI.panel(self, Rect2(100, 740, 880, 900), UI.C_FRAME, 40)
	UI.panel(self, Rect2(120, 760, 840, 860), UI.C_PEACH, 30)

	UI.label(self, "Usuário", Rect2(160, 790, 760, 50), 40, UI.C_TEXT)
	user_edit = UI.line_edit(self, Rect2(160, 845, 760, 100), "seu nome")
	UI.label(self, "Senha", Rect2(160, 975, 760, 50), 40, UI.C_TEXT)
	pass_edit = UI.line_edit(self, Rect2(160, 1030, 760, 100), "sua senha", true)

	UI.button(self, "Entrar", Rect2(160, 1200, 760, 120), 56, UI.C_RED, UI.C_WHITE, _on_login)
	UI.button(self, "Cadastrar", Rect2(160, 1350, 760, 120), 56, UI.C_RED_DARK, UI.C_WHITE, _on_register)

	msg = UI.label(self, "", Rect2(120, 1500, 840, 90), 36, UI.C_RED_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(self, "Voltar para a interface atual", Rect2(160, 1650, 760, 100), 42, UI.C_NAV, UI.C_WHITE,
		_on_return_to_current)


func _on_login() -> void:
	var err := GameState.login(user_edit.text, pass_edit.text)
	if err == "":
		logged_in.emit()
	else:
		msg.text = err


func _on_register() -> void:
	var err := GameState.register(user_edit.text, pass_edit.text)
	if err != "":
		msg.text = err
		return
	GameState.login(user_edit.text, pass_edit.text)
	logged_in.emit()


func _on_return_to_current() -> void:
	var error := get_tree().change_scene_to_file("res://ui/scenes/LoginScreen.tscn")
	if error != OK:
		push_error("Não foi possível voltar à interface atual: %s" % error_string(error))
