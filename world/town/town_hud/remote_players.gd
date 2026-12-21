class_name RemotePlayers
extends Node2D
## Gerencia os avatares dos jogadores remotos na cidade.
## O hub_world instancia este nó e chama sync_remote_nodes() quando a lista
## de jogadores remotos muda, e update_remote_nodes(delta) a cada frame.

const VOCATION_FRAMES := "res://entities/player/animations/%s.tres"

var _remote_nodes: Dictionary = {}  # id -> Node2D

## (Re)constrói os avatares com base na lista do NetworkManager.
## Chamado pelo hub_world quando NetworkManager.players_changed é emitido.
func sync_remote_nodes() -> void:
	# Remove avatares que saíram da cidade.
	for id in _remote_nodes.keys():
		if not NetworkManager.remote_players.has(id):
			_remote_nodes[id].queue_free()
			_remote_nodes.erase(id)

	# Cria avatares para jogadores novos.
	for id in NetworkManager.remote_players.keys():
		if _remote_nodes.has(id):
			continue
		var state: Dictionary = NetworkManager.remote_players[id]
		var avatar := Node2D.new()
		avatar.name = "Remote_%d" % int(id)
		avatar.position = state["pos"]
		avatar.add_child(_shadow(10.0))

		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		var frames_path := VOCATION_FRAMES % str(state["vocation"])
		if not ResourceLoader.exists(frames_path):
			frames_path = VOCATION_FRAMES % "knight"
		sprite.sprite_frames = load(frames_path)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.offset = Vector2(0, -14)
		sprite.play("idledown")
		Outfits.apply(sprite, ApiClient.outfit_catalog, str(state.get("outfit", "")))
		avatar.add_child(sprite)
		avatar.add_child(_name_tag(str(state["name"]), VOCATION_COLORS.get(str(state["vocation"]), Color.WHITE), -50))

		add_child(avatar)
		_remote_nodes[id] = avatar

## Atualiza posições e animações dos avatares remotos.
## Chamado pelo hub_world no _process(delta).
func update_remote_nodes(delta: float) -> void:
	for id in _remote_nodes.keys():
		if not NetworkManager.remote_players.has(id):
			continue
		var target: Vector2 = NetworkManager.remote_players[id]["pos"]
		var node: Node2D = _remote_nodes[id]
		node.position = node.position.lerp(target, clampf(delta * 10.0, 0.0, 1.0))
		var anim := str(NetworkManager.remote_players[id].get("anim", ""))
		var sprite := node.get_node_or_null("Sprite") as AnimatedSprite2D
		if sprite != null and not anim.is_empty() and sprite.sprite_frames.has_animation(anim) and sprite.animation != anim:
			sprite.play(anim)

## Reaplica trajes em todos os avatares (chamado quando ApiClient.outfits_changed é emitido).
func apply_outfits() -> void:
	for id in _remote_nodes.keys():
		var state: Dictionary = NetworkManager.remote_players.get(id, {})
		var sprite := _remote_nodes[id].get_node_or_null("Sprite") as CanvasItem
		if sprite != null:
			Outfits.apply(sprite, ApiClient.outfit_catalog, str(state.get("outfit", "")))

## ---------------------------------------------------------------------------
# Helpers privados

func _shadow(radius: float) -> Polygon2D:
	var shadow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU * float(i) / 16.0
		points.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.4))
	shadow.polygon = points
	shadow.color = Color(0.08, 0.09, 0.16, 0.35)
	shadow.z_index = -1
	return shadow

func _name_tag(text: String, color: Color, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2(0.5, 0.5)
	label.size = Vector2(240, 24)
	label.position = Vector2(-60, y)
	label.z_index = 20
	return label

# Cores de vocação (mesmas usadas no hub_world).
const VOCATION_COLORS := {
	"knight": Color("#E9C46A"),
	"paladin": Color("#8EE08A"),
	"sorcerer": Color("#F07A6A"),
	"druid": Color("#8FD3F0"),
}