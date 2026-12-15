extends RefCounted

const BUTTON_ART := {
	"back": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/backbutton.png"),
	"buy": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/buy-button.png"),
	"complete": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/completebutton.png"),
	"continue": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/continuebutton.png"),
	"credits": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/creditsbutton.png"),
	"exit": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/exitbutton.png"),
	"inventory": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/inventory-button.png"),
	"load game": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/loadgamebutton.png"),
	"main menu": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/mainmenu-button.png"),
	"map": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/map-button.png"),
	"multiplayer": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/multiplayerbutton.png"),
	"new game": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/newgamebutton.png"),
	"next": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/nextbutton.png"),
	"options": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/optionsbutton.png"),
	"pause": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/pausebutton.png"),
	"play": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/playbutton.png"),
	"quit": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/quit-button.png"),
	"save": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/savebutton.png"),
	"sell": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/sell-button.png"),
	"settings": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/settingsbutton.png"),
	"singleplayer": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/singleplayerbutton.png"),
	"start": preload("res://ui/art/images/dragon-huds/dragon-huds/buttons/startbutton.png")
}

static func apply_if_available(button: Button, action_name: String = "") -> void:
	var caption := action_name.strip_edges()
	if caption.is_empty():
		caption = str(button.get_meta("dragon_hud_caption", button.text)).strip_edges()

	var art_key := _art_key_for_action(caption)
	if art_key.is_empty():
		return

	var old_art := button.get_node_or_null("DragonHudArt")
	if old_art != null:
		button.remove_child(old_art)
		old_art.queue_free()

	var texture := BUTTON_ART[art_key] as Texture2D
	var art := TextureRect.new()
	art.name = "DragonHudArt"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if button.disabled:
		art.modulate = Color(0.72, 0.72, 0.72, 1.0)
	button.add_child(art)

	button.set_meta("dragon_hud_caption", caption)
	button.tooltip_text = caption
	button.text = ""
	button.custom_minimum_size.x = maxf(
		button.custom_minimum_size.x,
		texture.get_width() * 1.5
	)
	button.custom_minimum_size.y = maxf(
		button.custom_minimum_size.y,
		texture.get_height() * 1.5
	)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())

static func _art_key_for_action(action_name: String) -> String:
	var normalized := action_name.to_lower().strip_edges()
	match normalized:
		"voltar":
			return "back"
		"purchase", "comprar":
			return "buy"
		"max", "concluído":
			return "complete"
		"resume":
			return "continue"
		"quit to menu", "menu principal":
			return "main menu"
		"entrar no mundo", "entrar", "iniciar caça":
			return "start"
		"jogar":
			return "play"
		"opções":
			return "options"
		"sair do jogo":
			return "exit"
	return normalized if BUTTON_ART.has(normalized) else ""
