extends SceneTree
## Walks through the main UI flow and checks that every visible button leads
## somewhere and can be closed again.
##
## Run (any window size):
##   godot --path . --resolution 432x960 --script res://tests/ui_navigation_test.gd
## Prints "UI_NAVIGATION_PASSED" and exits 0 on success, exits 1 on failure.

const HUB := "res://ui/scenes/MainHubScreen.tscn"
const GAME := "res://world/arena/main.tscn"
const TOWN := "res://world/town/hub_world.tscn"
const RAIL_SHORTCUTS: Array[String] = [
	"Stats", "Missões", "Mercado", "NPCs", "Chefes", "Premium",
	"Correio", "Classif.", "Talentos", "Chat", "Dupla", "Evento",
]
const MODAL_SHORTCUTS: Array[String] = [
	"Stats", "Missões", "Mercado", "Chefes", "Talentos", "Chat", "Dupla",
]
const NAV_TABS_WITH_MODAL: Array[String] = ["Personagem", "Mochila", "Defesa", "Itens"]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_hub_modals()
	await _check_legacy_back("res://ui/scenes/class_menu.tscn")
	await _check_legacy_back("res://ui/scenes/meta_menu.tscn")
	await _check_game_hud_and_pause()
	await _check_town()

	if _failures.is_empty():
		print("UI_NAVIGATION_PASSED at ", root.get_visible_rect().size)
		quit(0)
	else:
		for failure in _failures:
			printerr("UI_NAVIGATION_FAILED: ", failure)
		quit(1)


func _check_hub_modals() -> void:
	await _open_scene(HUB)
	var hub := current_scene
	for shortcut_name in RAIL_SHORTCUTS:
		hub._on_shortcut_pressed(shortcut_name)
		await _frames(3)
		if shortcut_name in MODAL_SHORTCUTS:
			await _expect_modal_closes(hub, "atalho " + shortcut_name)
	for tab_name in NAV_TABS_WITH_MODAL:
		hub._on_navigation_selected(tab_name)
		await _frames(3)
		await _expect_modal_closes(hub, "aba " + tab_name)


func _expect_modal_closes(hub: Node, label: String) -> void:
	var modal: Node = hub._active_modal
	if not is_instance_valid(modal):
		_failures.append("%s não abriu nenhuma tela" % label)
		return
	if not modal.has_signal("back_pressed"):
		_failures.append("%s abriu uma tela sem botão de voltar" % label)
		return
	_check_fits_screen(modal, label)
	modal.back_pressed.emit()
	await _frames(3)
	if is_instance_valid(hub._active_modal):
		_failures.append("%s não fechou ao voltar" % label)


func _check_fits_screen(node: Node, label: String) -> void:
	# Every visible control of the screen should stay inside the window.
	var screen := root.get_visible_rect().grow(2.0)
	for control in _visible_controls(node):
		var rect := control.get_global_rect()
		if rect.size.x > screen.size.x + 1.0:
			_failures.append("%s: %s mais largo que a tela (%d > %d)" % [
				label, control.name, int(rect.size.x), int(screen.size.x)])
			return


func _visible_controls(node: Node) -> Array[Control]:
	var found: Array[Control] = []
	for child in node.get_children():
		if child is Control and (child as Control).is_visible_in_tree():
			found.append(child as Control)
		if not (child is ScrollContainer):
			found.append_array(_visible_controls(child))
	return found


func _check_legacy_back(scene_path: String) -> void:
	await _open_scene(scene_path)
	var back := current_scene.get_node_or_null("%BackButton") as Button
	if back == null:
		_failures.append("%s sem botão Back" % scene_path)
		return
	back.pressed.emit()
	await _seconds(1.2)
	if current_scene == null or current_scene.scene_file_path != TOWN:
		_failures.append("Back em %s não voltou para a cidade" % scene_path)


func _check_game_hud_and_pause() -> void:
	await _open_scene(GAME)
	await _frames(5)
	var game := current_scene
	var hud: Node = null
	for child in game.get_children():
		if child.has_signal("pause_requested") and child is CanvasLayer and child.get("health_bar") != null:
			hud = child
	if hud == null:
		_failures.append("HUD de vida e mana não aparece na partida")
		return
	if game.get_node("ArenaTimeUI").visible or game.get_node("ExperienceBar").visible:
		_failures.append("Timer ou barra de XP antigos continuam aparecendo junto com o HUD")

	hud.pause_button.pressed.emit()
	await _frames(3)
	var pause_menu := _find_pause_menu(game)
	if pause_menu == null or not paused:
		_failures.append("Botão Pausa do HUD não abriu o menu de pausa")
		paused = false
		return
	pause_menu.get_node("%ResumeButton").pressed.emit()
	await _seconds(0.6)
	if paused or is_instance_valid(pause_menu):
		_failures.append("Continuar não fechou o menu de pausa")
		paused = false

	hud.pause_button.pressed.emit()
	await _frames(3)
	pause_menu = _find_pause_menu(game)
	if pause_menu == null:
		_failures.append("Pausa não abriu pela segunda vez")
		return
	pause_menu.get_node("%QuitButton").pressed.emit()
	await _seconds(1.2)
	if current_scene == null or current_scene.scene_file_path != TOWN or paused:
		_failures.append("Sair da pausa não voltou para a cidade")


func _check_town() -> void:
	await _open_scene(TOWN)
	await _frames(5)
	var town := current_scene
	if town.get_node_or_null("NPCs") == null or town.get_node("NPCs").get_child_count() < 5:
		_failures.append("Cidade sem NPCs")
		return
	for npc_id in ["merchant", "smith", "banker", "mage", "quest", "guard"]:
		town.open_npc(npc_id)
		await _frames(2)
		var modal := _last_modal(town)
		if modal == null:
			_failures.append("NPC %s não abriu conversa" % npc_id)
			continue
		var buttons := modal.find_children("*", "Button", true, false)
		if buttons.size() < 3:
			_failures.append("Conversa com %s sem opções" % npc_id)
		modal.queue_free()
		await _frames(2)
	town.open_npc("smith")
	await _frames(2)
	_last_modal(town).find_child("TradeButton", true, false).pressed.emit()
	await _frames(3)
	var shop := town.get_children().filter(func(n: Node) -> bool: return n.get("merchant") == "smith")
	if shop.is_empty() or shop[0].find_children("Item_espada_de_espinho", "", true, false).is_empty():
		_failures.append("Ferreiro não abriu a loja de armas")
	else:
		shop[0].queue_free()
	await _frames(2)
	town.windows.portal.open_portal()
	await _frames(3)
	var portal := _last_modal(town)
	if portal == null or portal.find_children("Stage_*", "", true, false).size() < 5:
		_failures.append("Portal não mostrou as fases")
	else:
		var go := portal.find_child("Stage_dark_forest", true, false).find_child("Go", true, false) as Button
		if go == null or go.disabled:
			_failures.append("Portal não deixa entrar na Floresta Sombria")
		var soon := portal.find_child("Stage_poison_swamp", true, false).find_child("Go", true, false) as Button
		if soon == null or not soon.disabled:
			_failures.append("Fase futura deveria aparecer como Em breve")
		portal.queue_free()
	await _frames(2)
	if town.find_child("MenuButton", true, false) != null:
		_failures.append("A barra da cidade ainda tem o botão Menu")
	for entry in [["CharacterButton", "Personagem"], ["TalentsButton", "Talentos"]]:
		var bar_button := town.find_child(entry[0], true, false) as Button
		if bar_button == null:
			_failures.append("A barra da cidade não tem o botão %s" % entry[1])
			continue
		var before := town.get_child_count()
		bar_button.pressed.emit()
		await _frames(3)
		var screen: Node = town.get_child(town.get_child_count() - 1) if town.get_child_count() > before else null
		if screen == null or not screen.has_signal("back_pressed"):
			_failures.append("Botão %s não abriu a janela" % entry[1])
			continue
		_check_fits_screen(screen, "janela " + entry[1])
		screen.back_pressed.emit()
		await _frames(3)
		if is_instance_valid(screen) and not screen.is_queued_for_deletion():
			_failures.append("Janela %s não fechou ao voltar" % entry[1])
	var profile_button := town.find_child("CharacterButton", true, false) as Button
	if profile_button != null:
		profile_button.pressed.emit()
		await _frames(3)
		var profile: Node = town.get_child(town.get_child_count() - 1)
		if profile.find_child("SwitchCharacterButton", true, false) == null or profile.find_child("OptionsButton", true, false) == null:
			_failures.append("Janela Personagem sem Trocar personagem ou Opções")
		profile.queue_free()
		await _frames(2)
		town.find_child("ChatButton", true, false).pressed.emit()
	await _frames(2)
	var chat := _last_modal(town)
	if chat == null or chat.find_child("ChatInput", true, false) == null or chat.find_child("Tab_guild", true, false) == null:
		_failures.append("Janela Chat não abriu com as abas Global e Guilda")
	elif chat.find_child("ConnectButton", true, false) != null or town.find_child("OnlineButton", true, false) != null:
		_failures.append("Chat ainda tem Conectar ou o botão Online")
	else:
		chat.queue_free()


func _last_modal(town: Node) -> Node:
	var found: Node = null
	for child in town.get_children():
		if str(child.name).begins_with("Modal_") and not child.is_queued_for_deletion():
			found = child
	return found


func _find_pause_menu(game: Node) -> Node:
	for child in game.get_children():
		if child.has_node("%ResumeButton"):
			return child
	return null


func _open_scene(scene_path: String) -> void:
	paused = false
	var err := change_scene_to_file(scene_path)
	if err != OK:
		_failures.append("não abriu %s (erro %d)" % [scene_path, err])
	await _frames(4)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _seconds(duration: float) -> void:
	await create_timer(duration, true, false, true).timeout
	await _frames(2)
