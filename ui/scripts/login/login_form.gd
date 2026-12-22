class_name LoginForm
extends VBoxContainer
## Base of the forms on the login card (sign in, sign up, forgot password).
## A form builds its own fields and talks to the server; the screen that holds
## it listens to these signals to show messages, change form and change scene.

## Asks the screen for another form: "login", "signup" or "forgot".
signal mode_requested(mode: String)
## A line for the player to read.
signal message(text: String, color: Color)
## A request to the server started or ended; no form sends another meanwhile.
signal busy_changed(on: bool)
## The form got taller or shorter.
signal layout_changed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const ICON_EYE_OPEN: Texture2D = preload("res://ui/art/icons/eye_open.png")
const ICON_EYE_CLOSED: Texture2D = preload("res://ui/art/icons/eye_closed.png")
const COLOR_LINE := Color("#A8843E")
const MIN_PASSWORD := 6
## What to say for each error status of the server (0 = no answer).
const ERRORS := {
	0: "Não foi possível falar com o servidor. Confira sua internet e tente de novo.",
	401: "E-mail ou senha incorretos.",
	409: "Esse e-mail ou nome de personagem já está em uso.",
	429: "Muitas tentativas. Espere alguns minutos e tente de novo.",
}

var busy := false
var _submit_buttons: Array[Button] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build()


## Each form adds its fields here.
func _build() -> void:
	pass


## Called when the form shows up, with the e-mail typed in the sign-in form.
func open(_email: String) -> void:
	pass


## Stops (or frees) the buttons that talk to the server.
func set_busy(on: bool) -> void:
	busy = on
	for button in _submit_buttons:
		button.disabled = on


# ---------------------------------------------------------------- messages
func warn(text: String) -> void:
	message.emit(text, PixelUI.TERRACOTTA)


func show_error(result: Dictionary) -> void:
	warn(error_text(result))


static func error_text(result: Dictionary) -> String:
	return ERRORS.get(int(result.get("status", 0)), str(result.get("error", "Não foi possível entrar.")))


## Empty when the e-mail looks right; otherwise what to tell the player.
static func email_problem(email: String) -> String:
	return "" if email.contains("@") and email.contains(".") else "Digite um e-mail válido."


static func password_problem(password: String, repeated: String) -> String:
	if password.length() < MIN_PASSWORD:
		return "A senha precisa ter %d letras ou mais." % MIN_PASSWORD
	return "" if password == repeated else "As duas senhas não são iguais."


# ---------------------------------------------------------------- pieces
func add_title(title: String, subtitle: String = "") -> void:
	add_child(PixelUI.make_label(title, 32, PixelUI.GOLD, true))
	if not subtitle.is_empty():
		add_child(PixelUI.make_label(subtitle, 18, PixelUI.MUTED_TEXT, true))


## The gold button that sends the form; it stops while a request is on.
func add_submit(parent: Node, text: String, action: Callable) -> void:
	var button := PixelUI.make_button(text, Vector2(0, 48), true)
	button.pressed.connect(action)
	_submit_buttons.append(button)
	parent.add_child(button)


static func add_field(parent: Node, label_text: String, placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	PixelUI.style_line_edit(field)
	_field_box(parent, label_text).add_child(field)
	return field


static func add_email(parent: Node, label_text: String = "E-mail") -> LineEdit:
	var field := add_field(parent, label_text, "seu@email.com")
	field.virtual_keyboard_type = web_safe_keyboard(LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS)
	return field


## A password field with the eye button that shows what was typed.
static func add_password(parent: Node, label_text: String, placeholder: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	_field_box(parent, label_text).add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.secret = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	PixelUI.style_line_edit(field)
	row.add_child(field)
	var eye := PixelUI.make_button("", Vector2(52, 44))
	eye.size_flags_horizontal = Control.SIZE_SHRINK_END
	eye.tooltip_text = "Mostrar senha"
	var eye_icon := put_icon(eye, ICON_EYE_OPEN, 26)
	eye.pressed.connect(func() -> void:
		field.secret = not field.secret
		eye_icon.texture = ICON_EYE_OPEN if field.secret else ICON_EYE_CLOSED
		eye.tooltip_text = "Mostrar senha" if field.secret else "Esconder senha"
	)
	row.add_child(eye)
	return field


static func _field_box(parent: Node, label_text: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	box.add_child(PixelUI.make_label(label_text, 20, PixelUI.INK, false))
	return box


## Enter in a field moves on to the next one.
static func chain(fields: Array[LineEdit]) -> void:
	for i in fields.size() - 1:
		fields[i].text_submitted.connect(func(_text: String) -> void: fields[i + 1].grab_focus())


static func make_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	return column


## A text in the middle of a horizontal line.
static func make_titled_line(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := PixelUI.make_label(text, 20, PixelUI.GOLD, true)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(_make_line())
	row.add_child(label)
	row.add_child(_make_line())
	return row


static func _make_line() -> ColorRect:
	var line := ColorRect.new()
	line.color = COLOR_LINE
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## A flat text button that goes to another form or step.
static func make_link(text: String, align: HorizontalAlignment, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.alignment = align
	btn.custom_minimum_size = Vector2(0, 36)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", PixelUI.GOLD)
	btn.add_theme_color_override("font_outline_color", Color("#140A10"))
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_color_override("font_hover_color", PixelUI.TERRACOTTA)
	btn.add_theme_color_override("font_pressed_color", PixelUI.SELECTED)
	btn.pressed.connect(action)
	return btn


## Puts an icon in the middle of a button that has no text.
static func put_icon(btn: Button, texture: Texture2D, side: float) -> TextureRect:
	btn.text = ""
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	btn.add_child(holder)
	return icon


## In the browser, e-mail and number keyboards turn the field into an
## <input type="email"/"number">, which can't place the cursor; the engine then
## stops with an error on every tap. The plain keyboard works everywhere.
static func web_safe_keyboard(kind: LineEdit.VirtualKeyboardType) -> LineEdit.VirtualKeyboardType:
	return LineEdit.KEYBOARD_TYPE_DEFAULT if OS.has_feature("web") else kind
