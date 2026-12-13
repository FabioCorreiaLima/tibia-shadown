class_name HuntScreen
extends Control
## Tela principal "Tumba do Faraó". Mostra energia e caça em tempo real.
## Ações de navegação saem por nav_requested; o main.gd decide o que abrir.

signal nav_requested(target: String)

## [nome, nível, vocação]
const CHARACTERS := [
	["Paly Sofredor", 321, "Paladin"],
	["paladino 1", 306, "Paladin"],
	["tibia src", 292, "Paladin"],
	["druida T", 289, "Druid"],
	["pala src", 289, "Paladin"],
	["tenebra src", 296, "Paladin"],
]

var modal: Control
var modal_open := false
var selected_row := 2

var gold_label: Label
var gems_label: Label
var energy_label: Label
var energy_timer: Label
var hunt_title: Label
var hunt_time: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(UI.W, UI.H)
	_build_hunt_screen()
	_build_character_modal()

	# Atualiza energia, caça e recompensas a cada segundo
	var tick := Timer.new()
	tick.wait_time = 1.0
	tick.timeout.connect(_on_tick)
	add_child(tick)
	tick.start()

	refresh_header()


func refresh_header() -> void:
	var d := GameState.current()
	if d.is_empty():
		return
	gold_label.text = UI.fmt_num(d["gold"])
	gems_label.text = str(int(d["gems"]))

	var e := GameState.energy_now()
	energy_label.text = "%d/%d" % [e, GameState.ENERGY_MAX]
	var next := GameState.energy_next_in()
	energy_timer.text = "" if next == 0 else UI.fmt_time(next)

	var left := GameState.hunt_remaining()
	if left > 0:
		hunt_title.text = "Caçando"
		hunt_time.text = UI.fmt_time(left)
	else:
		hunt_title.text = "Iniciar caça"
		hunt_time.text = "-%d energia" % GameState.HUNT_COST


func _on_tick() -> void:
	var reward := GameState.collect_hunt()
	if reward != "":
		Bus.toast.emit(reward, "success")
	refresh_header()


func _on_hunt_pressed() -> void:
	var left := GameState.hunt_remaining()
	if left > 0:
		Bus.toast.emit("Caça em andamento: %s" % UI.fmt_time(left), "info")
		return
	var err := GameState.start_hunt()
	if err != "":
		Bus.toast.emit(err, "error")
	else:
		Bus.toast.emit("Caça iniciada!", "success")
	refresh_header()


# ======================================================================
#  TELA PRINCIPAL
# ======================================================================
func _build_hunt_screen() -> void:
	UI.rect(self, Rect2(0, 0, UI.W, 1000), UI.C_SKY)
	UI.rect(self, Rect2(0, 1000, UI.W, 1400), UI.C_FOREST)
	UI.rect(self, Rect2(0, 2200, UI.W, 200), UI.C_FOREST_DARK)

	# Cabeçalho
	UI.panel(self, Rect2(12, 100, 180, 180), Color("#5a4a52"), 26, 8, UI.C_FRAME)
	UI.rect(self, Rect2(30, 118, 144, 144), Color("#8c8e96"))
	UI.label(self, GameState.current_user, Rect2(215, 105, 300, 60), 46, UI.C_GREEN,
		HORIZONTAL_ALIGNMENT_LEFT, 4)
	UI.label(self, "Trimera", Rect2(215, 158, 170, 40), 30, UI.C_TEXT)
	UI.label(self, "Nv. 466", Rect2(215, 200, 160, 40), 32, UI.C_TEXT)
	UI.label(self, "Sapo Xamã", Rect2(820, 275, 250, 40), 34, UI.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.rect(self, Rect2(215, 246, 850, 12), UI.C_FRAME_LIGHT)
	UI.rect(self, Rect2(215, 246, 845, 12), UI.C_BLUE)

	energy_label = _stat_box(Rect2(378, 163, 222, 62), UI.C_YELLOW)
	energy_timer = UI.label(self, "", Rect2(480, 218, 120, 26), 22, UI.C_WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 2)
	gems_label = _stat_box(Rect2(612, 163, 222, 62), Color("#4aa8ff"))
	gold_label = _stat_box(Rect2(846, 163, 222, 62), Color("#f0a020"))

	UI.button(self, "Sair", Rect2(900, 40, 150, 56), 34, UI.C_RED, UI.C_WHITE, _on_logout)

	# Título
	UI.label(self, "Tumba do", Rect2(240, 350, 600, 110), 96, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 8)
	UI.label(self, "Faraó", Rect2(240, 425, 600, 110), 96, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 8)
	UI.label(self, "Finalizado", Rect2(340, 520, 400, 60), 42, UI.C_GREEN, HORIZONTAL_ALIGNMENT_CENTER, 4)

	# Painel esquerdo
	UI.panel(self, Rect2(15, 420, 200, 1360), UI.C_SIDE, 16)
	var left_items := ["Stats", "Missões", "Mercado", "NPCs", "Chefes", "Premium"]
	var left_y := [470.0, 690.0, 910.0, 1130.0, 1330.0, 1555.0]
	for i in left_items.size():
		UI.panel(self, Rect2(70, left_y[i], 110, 110), Color("#b06a4a"), 14, 6, UI.C_OUTLINE)
		UI.label(self, left_items[i], Rect2(20, left_y[i] + 128, 190, 50), 40, UI.C_WHITE,
			HORIZONTAL_ALIGNMENT_CENTER, 3)
	_flat_button(Rect2(15, 900, 200, 200), "mercado")

	# Painel direito
	UI.panel(self, Rect2(875, 420, 190, 1140), UI.C_SIDE, 16)
	var right_items := ["Correio", "Classif.", "Clã", "Amigos"]
	var right_y := [470.0, 690.0, 910.0, 1140.0]
	for i in right_items.size():
		UI.panel(self, Rect2(930, right_y[i], 110, 110), Color("#b06a4a"), 14, 6, UI.C_OUTLINE)
		UI.label(self, right_items[i], Rect2(880, right_y[i] + 128, 180, 50), 40, UI.C_WHITE,
			HORIZONTAL_ALIGNMENT_CENTER, 3)
	UI.label(self, "01d 13h", Rect2(880, 1470, 180, 50), 38, UI.C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 3)
	_flat_button(Rect2(875, 900, 190, 200), "cla")

	# Cartão do evento
	UI.panel(self, Rect2(292, 628, 500, 500), UI.C_FRAME, 40)
	UI.rect(self, Rect2(308, 644, 468, 468), UI.C_SAND)
	UI.label(self, "Perigo 11", Rect2(380, 655, 220, 60), 46, UI.C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, 5)
	UI.label(self, "(02d 12h)", Rect2(600, 655, 180, 60), 36, UI.C_YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 4)
	UI.rect(self, Rect2(330, 1060, 430, 50), Color(0, 0, 0, 0.45))
	UI.label(self, "Caça em andamento...", Rect2(340, 1060, 420, 50), 36, UI.C_WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 4)
	var mobs := [
		Vector2(410, 700), Vector2(560, 760), Vector2(650, 790), Vector2(330, 750),
		Vector2(450, 830), Vector2(540, 840), Vector2(640, 900), Vector2(500, 910),
		Vector2(730, 880), Vector2(460, 980), Vector2(580, 970), Vector2(360, 960),
		Vector2(700, 990),
	]
	for p in mobs:
		UI.rect(self, Rect2(p.x, p.y, 44, 44), Color("#8f7f6a"))

	# Botões principais
	UI.button(self, "Desafio", Rect2(418, 1190, 252, 160), 44, UI.C_RED, UI.C_WHITE, _emit_nav.bind("desafio"))
	UI.button(self, "Caça", Rect2(280, 1385, 250, 160), 44, UI.C_RED, UI.C_YELLOW, _on_hunt_pressed)
	UI.button(self, "Treino", Rect2(558, 1385, 250, 160), 44, UI.C_RED, UI.C_WHITE, _emit_nav.bind("treino"))

	# Descrição do modo
	UI.panel(self, Rect2(232, 1585, 624, 360), UI.C_DARK_PANEL, 14)
	UI.label(self, "Modo caça", Rect2(232, 1610, 624, 70), 52, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3)
	UI.label(self, "Evolua seu personagem automaticamente enquanto o mesmo enfrenta uma exaustiva caça.",
		Rect2(270, 1690, 540, 220), 36, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3)

	# Botão de caça (mostra o cronômetro quando está caçando)
	var hunting := UI.button(self, "", Rect2(358, 1990, 374, 170), 40, UI.C_RED, UI.C_WHITE,
		_on_hunt_pressed)
	hunt_title = UI.label(hunting, "", Rect2(0, 18, 374, 80), 60, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4)
	hunt_time = UI.label(hunting, "", Rect2(0, 100, 374, 50), 40, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3)

	# Barra de navegação inferior
	UI.rect(self, Rect2(0, 2200, UI.W, 200), UI.C_NAV_DARK)
	var nav_x := [0.0, 222.0, 435.0, 655.0, 870.0]
	var nav_w := [210.0, 200.0, 210.0, 205.0, 210.0]
	var nav_target := ["mercado", "inventario", "batalha", "cla", "stats"]
	for i in 5:
		var active := i == 2
		var bg := UI.C_YELLOW if active else UI.C_NAV
		var b := UI.button(self, "", Rect2(nav_x[i], 2215, nav_w[i], 185), 40, bg, UI.C_WHITE,
			_emit_nav.bind(nav_target[i]))
		b.add_theme_stylebox_override("normal", UI.box(bg, 6, 0, UI.C_NAV_DARK))
		if active:
			UI.label(b, "Batalha", Rect2(0, 130, nav_w[i], 50), 40, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4)

	# Toque no cabeçalho abre o seletor de personagem
	_flat_button(Rect2(12, 100, 520, 190), "personagem")


func _stat_box(area: Rect2, icon_color: Color) -> Label:
	UI.panel(self, area, Color(0.18, 0.14, 0.16, 0.7), 10)
	UI.rect(self, Rect2(area.position.x + 20, area.position.y + 18, 26, 26), icon_color)
	return UI.label(self, "", Rect2(area.position.x + 50, area.position.y, area.size.x - 60, area.size.y),
		42, UI.C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 3)


## Área tocável invisível sobre um ícone do cenário.
func _flat_button(area: Rect2, target: String) -> void:
	var b := Button.new()
	b.position = area.position
	b.size = area.size
	b.flat = true
	b.pressed.connect(_emit_nav.bind(target))
	add_child(b)


func _emit_nav(target: String) -> void:
	if target == "personagem":
		_open_modal()
	else:
		nav_requested.emit(target)


func _on_logout() -> void:
	nav_requested.emit("sair")


# ======================================================================
#  MODAL - Selecione o personagem
# ======================================================================
func _build_character_modal() -> void:
	if modal:
		modal.queue_free()
	modal = Control.new()
	modal.position = Vector2.ZERO
	modal.size = Vector2(UI.W, UI.H)
	modal.visible = modal_open
	add_child(modal)

	UI.rect(modal, Rect2(0, 0, UI.W, UI.H), Color(0, 0, 0, 0.5))
	UI.panel(modal, Rect2(40, 440, 1000, 1600), UI.C_FRAME, 40)
	UI.panel(modal, Rect2(62, 462, 956, 1556), UI.C_PEACH, 30)
	UI.label(modal, "Selecione o personagem", Rect2(60, 468, 960, 90), 62, UI.C_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER)

	for i in CHARACTERS.size():
		var data = CHARACTERS[i]
		var is_sel := i == selected_row
		var y := 562.0 + i * 213.0
		var bg := UI.C_ROW_SEL if is_sel else UI.C_ROW
		var txt := UI.C_WHITE if is_sel else UI.C_TEXT

		var row := Button.new()
		row.position = Vector2(120, y)
		row.size = Vector2(840, 190)
		row.add_theme_stylebox_override("normal", UI.box(bg, 22))
		row.add_theme_stylebox_override("hover", UI.box(bg, 22))
		row.add_theme_stylebox_override("focus", UI.box(bg, 22))
		row.add_theme_stylebox_override("pressed", UI.box(UI.C_ROW_SEL, 22))
		row.pressed.connect(_on_row_pressed.bind(i))
		modal.add_child(row)

		var icon_color := Color("#e0c04a") if data[2] == "Paladin" else Color("#4f8f3a")
		UI.panel(row, Rect2(50, 35, 120, 120), icon_color, 14, 4, UI.C_OUTLINE)
		UI.label(row, "%s (%d)" % [data[0], data[1]], Rect2(218, 20, 600, 60), 46, txt)
		UI.label(row, "Mundo: Tenebra\nVocação: %s" % data[2], Rect2(218, 78, 600, 100), 36, txt)

	UI.button(modal, "", Rect2(108, 1872, 130, 110), 40, UI.C_RED, UI.C_WHITE, _on_trash)
	UI.button(modal, "Ok", Rect2(736, 1876, 236, 110), 56, UI.C_RED, UI.C_WHITE, _on_ok)
	UI.button(modal, "X", Rect2(995, 410, 70, 70), 44, UI.C_RED, UI.C_WHITE, _close_modal)


func _on_row_pressed(index: int) -> void:
	selected_row = index
	_build_character_modal()


func _open_modal() -> void:
	modal_open = true
	_build_character_modal()
	modal.visible = true


func _close_modal() -> void:
	modal_open = false
	modal.visible = false


func _on_ok() -> void:
	Bus.toast.emit("Personagem selecionado: %s" % CHARACTERS[selected_row][0], "success")
	_close_modal()


func _on_trash() -> void:
	var nome: String = CHARACTERS[selected_row][0]
	Bus.confirm_requested.emit("Excluir o personagem %s?" % nome, _do_delete_character)


func _do_delete_character() -> void:
	Bus.toast.emit("Exclusão de personagem ainda não está disponível.", "info")
