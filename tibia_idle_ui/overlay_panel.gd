class_name OverlayPanel
extends Control
## Base dos painéis sobrepostos (mochila, mercado, clã): moldura, botão X e
## lista com rolagem. Subclasses implementam _build_content().
## Feedback vai para o Bus (notificações e confirmações), não para labels fixos.

signal closed

var content: Control
var list_box: VBoxContainer
var title_label: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(UI.W, UI.H)
	UI.panel(self, Rect2(40, 300, 1000, 1900), UI.C_FRAME, 40)
	UI.panel(self, Rect2(62, 322, 956, 1856), UI.C_PEACH, 30)
	title_label = UI.label(self, "", Rect2(60, 335, 960, 90), 62, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(self, "X", Rect2(995, 270, 70, 70), 44, UI.C_RED, UI.C_WHITE, _close)

	content = Control.new()
	content.position = Vector2(90, 440)
	content.size = Vector2(900, 1650)
	add_child(content)

	_build_content()


func _build_content() -> void:
	pass


## Cria a lista com rolagem, começando em `top` (relativo ao conteúdo).
func make_list(top: float = 80.0) -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, top)
	scroll.size = Vector2(900, 1650 - top)
	content.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.custom_minimum_size = Vector2(880, 0)
	list_box.add_theme_constant_override("separation", 14)
	scroll.add_child(list_box)


## Mostra o resultado de uma ação: erro se `err` não estiver vazio, senão sucesso.
func report(err: String, ok_text: String) -> void:
	if err != "":
		Bus.toast.emit(err, "error")
	else:
		Bus.toast.emit(ok_text, "success")


## Pede confirmação antes de uma ação irreversível.
func ask(text: String, on_yes: Callable) -> void:
	Bus.confirm_requested.emit(text, on_yes)


func clear_list() -> void:
	for c in list_box.get_children():
		c.queue_free()


func add_header(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 46)
	l.add_theme_color_override("font_color", UI.C_FRAME)
	l.custom_minimum_size = Vector2(880, 70)
	list_box.add_child(l)


func add_text(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 38)
	l.add_theme_color_override("font_color", UI.C_TEXT)
	l.custom_minimum_size = Vector2(880, 60)
	list_box.add_child(l)


func add_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(880, 100)
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	list_box.add_child(row)
	return row


func row_label(row: HBoxContainer, text: String, font_size := 38) -> Label:
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", UI.C_TEXT)
	row.add_child(l)
	return l


func row_button(row: HBoxContainer, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 90)
	UI.style_button(b, UI.C_RED, UI.C_WHITE, 34)
	b.pressed.connect(on_press)
	UI.juice(b)
	row.add_child(b)
	return b


func _close() -> void:
	closed.emit()
