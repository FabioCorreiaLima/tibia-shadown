extends Control
## Roteador, layout responsivo e camadas de interface.
##
## Camadas (de baixo para cima):
##   bg          cor de fundo que preenche a tela inteira
##   dim         véu escuro quando um painel está aberto
##   stage       telas e painéis, desenhados em 1080x2400
##   top_stage   notificações (Toast) e caixas de confirmação
##
## Os dois "palcos" são escalados e centralizados na área segura da tela,
## então o layout se adapta a celulares e tablets em retrato sem distorcer.

var bg: ColorRect
var dim: ColorRect
var stage: Control
var top_stage: Control
var screen: Control
var overlay: OverlayPanel
var dialog: ConfirmDialog
var toast: Toast


func _ready() -> void:
	bg = UI.rect(self, Rect2(0, 0, 0, 0), UI.C_FOREST_DARK)
	dim = UI.rect(self, Rect2(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.visible = false

	stage = _make_stage()
	top_stage = _make_stage()

	toast = Toast.new()
	top_stage.add_child(toast)
	Bus.confirm_requested.connect(_on_confirm_requested)

	get_viewport().size_changed.connect(_layout)
	_layout()

	if GameState.current_user != "":
		_show_hunt()
	else:
		_show_login()


func _make_stage() -> Control:
	var c := Control.new()
	c.size = Vector2(UI.W, UI.H)
	add_child(c)
	return c


## Recalcula escala e posição dos palcos para a área segura da tela.
func _layout() -> void:
	var vp := get_viewport_rect().size
	bg.position = Vector2.ZERO
	bg.size = vp
	dim.position = Vector2.ZERO
	dim.size = vp

	var area := _safe_rect(vp)
	var s := minf(area.size.x / UI.W, area.size.y / UI.H)
	var origin := area.position + (area.size - Vector2(UI.W, UI.H) * s) * 0.5
	for c in [stage, top_stage]:
		c.scale = Vector2(s, s)
		c.position = origin


## Área útil da tela, sem notch, barra de status e barra de gestos.
func _safe_rect(vp: Vector2) -> Rect2:
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Rect2(Vector2.ZERO, vp)
	var screen_size := Vector2(DisplayServer.screen_get_size())
	var left := maxf(0.0, safe.position.x)
	var top := maxf(0.0, safe.position.y)
	var right := maxf(0.0, screen_size.x - (safe.position.x + safe.size.x))
	var bottom := maxf(0.0, screen_size.y - (safe.position.y + safe.size.y))
	var rect := Rect2(left, top, vp.x - left - right, vp.y - top - bottom)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return Rect2(Vector2.ZERO, vp)
	return rect


func _notification(what: int) -> void:
	# Botão voltar do Android: fecha primeiro a caixa de confirmação, depois o painel
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(dialog):
			dialog.queue_free()
		elif overlay:
			_close_overlay()


func _show_login() -> void:
	var s := LoginScreen.new()
	s.logged_in.connect(_show_hunt)
	_set_screen(s)


func _show_hunt() -> void:
	var s := HuntScreen.new()
	s.nav_requested.connect(_on_nav)
	_set_screen(s)


func _set_screen(s: Control) -> void:
	if screen:
		screen.queue_free()
	screen = s
	stage.add_child(s)
	_fade_in(s)


func _fade_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.25)


func _on_nav(target: String) -> void:
	match target:
		"sair":
			Bus.confirm_requested.emit("Sair da conta?", _do_logout)
		"mercado":
			_open_overlay(MarketScreen.new())
		"inventario":
			_open_overlay(InventoryScreen.new())
		"cla":
			_open_overlay(GuildScreen.new())
		"stats", "batalha":
			pass
		_:
			Bus.toast.emit("Em breve.", "info")


func _do_logout() -> void:
	_close_overlay()
	GameState.logout()
	_show_login()


func _on_confirm_requested(text: String, on_yes: Callable) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	dialog = ConfirmDialog.new()
	top_stage.add_child(dialog)
	dialog.setup(text, on_yes)


func _open_overlay(p: OverlayPanel) -> void:
	_close_overlay()
	overlay = p
	p.closed.connect(_close_overlay)
	stage.add_child(p)
	_fade_in(p)
	dim.visible = true


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	dim.visible = false
	if screen is HuntScreen:
		(screen as HuntScreen).refresh_header()
