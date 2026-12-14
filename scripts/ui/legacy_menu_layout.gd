extends Node
## Keeps the older .tscn menus (main, options, pause, end, class, meta,
## upgrade) usable on any window size. Add it as a child of the menu's
## CanvasLayer with LegacyMenuLayout.install(...). It:
##  - puts the same full-screen background used by the new pixel UI behind
##    the menu (the old TileMap backgrounds only covered a 640x360 area),
##  - sizes the main panel to the viewport width (clamped),
##  - picks a GridContainer column count that fits the viewport width.
## Connections use methods (not lambdas) so they are dropped automatically
## when the menu is freed.

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var panel: Control
var min_width := 280.0
var max_width := 400.0
var side_margin := 24.0
var grid: GridContainer
var grid_item_width := 180.0
var grid_max_columns := 4


static func install(
	layer: CanvasLayer,
	target_panel: Control = null,
	add_background: bool = true,
	panel_min_width: float = 280.0,
	panel_max_width: float = 400.0
) -> Node:
	var helper: Node = (load("res://scripts/ui/legacy_menu_layout.gd") as GDScript).new()
	helper.name = "LegacyMenuLayout"
	helper.panel = target_panel
	helper.min_width = panel_min_width
	helper.max_width = panel_max_width
	if add_background:
		var background := PixelUI.make_background()
		layer.add_child(background)
		layer.move_child(background, 0)
	# Crisp pixel art for the fantasy frames and buttons (inherited by the
	# cards these menus add later).
	for child in layer.get_children():
		if child is CanvasItem:
			(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The old .tscn buttons were sized for the 640x360 art; give them a
	# comfortable touch height with the new framed style.
	for node in layer.find_children("*", "Button", true, false):
		var button := node as Button
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 42.0)
		if button.get_parent() is VBoxContainer:
			button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, 200.0)
	if target_panel is PanelContainer:
		# the main panel of each menu gets the ornate gold frame
		target_panel.add_theme_stylebox_override("panel", FantasySkin.ornate_panel_style())
	layer.add_child(helper)
	return helper


func fit_grid(target_grid: GridContainer, item_width: float, max_columns: int = 4) -> void:
	grid = target_grid
	grid_item_width = item_width
	grid_max_columns = max_columns
	_update_layout()


func _ready() -> void:
	get_viewport().size_changed.connect(_update_layout)
	_update_layout()


func _update_layout() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var vp_size := viewport.get_visible_rect().size
	if panel != null and is_instance_valid(panel):
		var width := clampf(vp_size.x - side_margin * 2.0, min_width, max_width)
		panel.custom_minimum_size.x = minf(width, vp_size.x - 8.0)
	if grid != null and is_instance_valid(grid):
		var separation := float(grid.get_theme_constant("h_separation"))
		var usable := vp_size.x - side_margin * 2.0
		var columns := int(floor((usable + separation) / (grid_item_width + separation)))
		grid.columns = clampi(columns, 1, grid_max_columns)
