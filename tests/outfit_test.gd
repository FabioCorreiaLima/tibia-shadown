extends SceneTree
## Checks outfits (trajes) in town: the traveler Caio offers them, the window
## lists the catalog with prices, an outfit from the server dyes this
## character's sprite and another player's, and the adventurer's outfit takes
## the dye off. Some outfits change the whole drawing instead.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/outfit_test.gd
## Prints "OUTFIT_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
const CATALOG := [
	{"key": "aventureiro", "title": "Traje de aventureiro", "priceGems": 0, "tint": "#ffffff", "strength": 0},
	{"key": "rubi", "title": "Traje rubi", "priceGems": 25, "tint": "#ff5a5a", "strength": 0.8},
	{"key": "safira", "title": "Traje safira", "priceGems": 25, "tint": "#668cff", "strength": 0.8},
	{"key": "arqueiro_celeste", "title": "Arqueiro Celeste", "priceGems": 80, "tint": "#ffffff", "strength": 0},
]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var err := change_scene_to_file(TOWN)
	if err != OK:
		_fail("não abriu a cidade (erro %d)" % err)
	else:
		await _frames(6)
		if current_scene == null or current_scene.get("windows") == null:
			_fail("a cidade não carregou o script com os trajes")
		else:
			await _check_outfits(current_scene)
	if _failures.is_empty():
		print("OUTFIT_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("OUTFIT_TEST_FAILED: ", failure)
		quit(1)


func _check_outfits(town: Node) -> void:
	var api: Node = root.get_node("ApiClient")
	var net: Node = root.get_node("NetworkManager")
	var own := town.player.get_node_or_null("%PlayerTexture") as AnimatedSprite2D

	# The server's answer: the catalog, what the character owns and wears.
	api.outfits.apply({"catalog": CATALOG, "owned": ["aventureiro", "rubi"], "worn": "rubi", "gems": 5})
	await _frames(2)
	if str(api.outfits.worn) != "rubi":
		_fail("o traje vestido deveria ser rubi, veio %s" % str(api.outfits.worn))
	var mat := own.material as ShaderMaterial if own != null else null
	if mat == null or absf(float(mat.get_shader_parameter("strength")) - 0.8) > 0.01:
		_fail("o personagem deveria estar tingido com o traje rubi")

	# The adventurer's outfit takes the dye off.
	api.outfits.apply({"worn": "aventureiro"})
	await _frames(2)
	if own != null and own.material != null:
		_fail("o traje de aventureiro deveria tirar a tinta da roupa")
	if str(api.outfits.worn) != "":
		_fail("o traje de aventureiro se guarda como vazio, veio %s" % str(api.outfits.worn))

	# An outfit with its own drawing changes the animations and the size, and back.
	var knight: SpriteFrames = own.sprite_frames
	api.outfits.apply({"worn": "arqueiro_celeste"})
	await _frames(2)
	if own.sprite_frames == knight or not own.sprite_frames.has_animation("attackup"):
		_fail("o Arqueiro Celeste deveria trocar o desenho do personagem")
	if own.get_parent().scale.x >= 1.0:
		_fail("o traje desenhado deveria ficar do tamanho do personagem")
	if own.sprite_frames.get_animation_loop("attackdown"):
		_fail("o golpe do traje não pode se repetir sozinho, ou o personagem trava")
	api.outfits.apply({"worn": "aventureiro"})
	await _frames(2)
	if own.sprite_frames != knight or own.get_parent().scale.x >= 1.0:
		_fail("o traje de aventureiro deveria trazer o desenho da vocação de volta")

	# Another player in town arrives dressed, and changes outfit later.
	net.room.players[88] = {"name": "Gil", "vocation": "druid", "level": 3, "outfit": "safira", "pos": town.player.global_position + Vector2(200, 0)}
	net.room.players_changed.emit()
	await _frames(2)
	var other: AnimatedSprite2D = town._remote_players._remote_nodes[88].get_node("Sprite")
	var other_mat := other.material as ShaderMaterial
	if other_mat == null or Color(other_mat.get_shader_parameter("tint")).to_html(false) != "668cff":
		_fail("o outro jogador deveria aparecer com o traje safira")
	net._handle({"t": "outfit", "id": 88, "outfit": ""})
	await _frames(2)
	if other.material != null:
		_fail("quando o outro jogador volta ao traje de aventureiro, a tinta deveria sair")

	net._handle({"t": "outfit", "id": 88, "outfit": "arqueiro_celeste"})
	await _frames(2)
	if not str(other.sprite_frames.resource_path).contains("arqueiro_celeste"):
		_fail("o outro jogador deveria aparecer com o desenho do traje")
	if other.scale.x >= 1.0:
		_fail("o traje desenhado do outro jogador deveria ficar do tamanho do personagem")
	net._handle({"t": "outfit", "id": 88, "outfit": "../../enemies/animations/lich"})
	await _frames(2)
	if not str(other.sprite_frames.resource_path).ends_with("druid.tres") or other.scale != Vector2.ONE:
		_fail("um traje desconhecido deveria mostrar a vocação")

	# The traveler Caio offers the outfits; the window shows prices and what is owned.
	town.open_npc("traveler")
	await _frames(2)
	var button := town.find_child("OutfitsButton", true, false) as Button
	if button == null:
		_fail("o Viajante Caio deveria oferecer Ver trajes")
		return
	button.pressed.emit()
	await _frames(3)
	var list := town.find_child("OutfitList", true, false)
	if list == null or list.get_child_count() != CATALOG.size():
		_fail("a janela de trajes deveria listar %d trajes" % CATALOG.size())
	if town.find_child("Outfit_safira", true, false) == null:
		_fail("o traje safira deveria ter o botão de comprar")
	var texts: Array[String] = []
	for entry in CATALOG:
		texts.append(town.windows.outfits.outfit_state_text(entry, "aventureiro"))
	if texts != ["Você está usando", "Já é seu", "À venda", "À venda"]:
		_fail("os textos dos trajes vieram errados: %s" % str(texts))
	if ErrorText.of("NOT_ENOUGH_GEMS").is_empty():
		_fail("faltou o texto para quando não há gemas")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(message: String) -> void:
	_failures.append(message)
