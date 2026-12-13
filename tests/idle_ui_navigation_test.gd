extends Node

const ORIGINAL_LOGIN := "res://scenes/ui/LoginScreen.tscn"
const IDLE_MAIN := "res://tibia_idle_ui/main.tscn"


func _ready() -> void:
	var error := get_tree().change_scene_to_file(ORIGINAL_LOGIN)
	if error != OK:
		_fail("Não foi possível abrir a tela de login original.")
		return
	await get_tree().process_frame
	await get_tree().process_frame

	var idle_button := _find_button(get_tree().current_scene, "Abrir interface Tibia Idle")
	if idle_button == null:
		_fail("Link para a interface Idle não foi encontrado.")
		return
	idle_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame

	if get_tree().current_scene.scene_file_path != IDLE_MAIN:
		_fail("O link não abriu a cena principal Idle.")
		return

	var return_button := _find_button(get_tree().current_scene, "Voltar para a interface atual")
	if return_button == null:
		_fail("Link de retorno à interface original não foi encontrado.")
		return
	return_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame

	if get_tree().current_scene.scene_file_path != ORIGINAL_LOGIN:
		_fail("O link de retorno não abriu a tela original.")
		return

	print("Idle UI navigation passed.")
	get_tree().quit()


func _find_button(node: Node, target_text: String) -> Button:
	if node is Button and (node as Button).text == target_text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, target_text)
		if found != null:
			return found
	return null


func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
