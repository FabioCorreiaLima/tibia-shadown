class_name RemotePlayers
extends Node2D
## Gerencia os avatares dos jogadores remotos na cidade.
## O hub_world instancia este nó e chama sync_remote_nodes() quando a lista
## de jogadores remotos muda, e update_remote_nodes(delta) a cada frame.

var _remote_nodes: Dictionary = {}  # id -> RemoteCharacter


## Ordena cada avatar pela altura na tela, junto com o jogador e os NPCs.
func _init() -> void:
	y_sort_enabled = true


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
		var avatar := RemoteCharacter.new(NetworkManager.remote_players[id])
		avatar.name = "Remote_%d" % int(id)
		add_child(avatar)
		_remote_nodes[id] = avatar


## O avatar deste jogador, ou null se ele não está aqui.
func figure(id: int) -> RemoteCharacter:
	return _remote_nodes.get(id)


## Atualiza posições e animações dos avatares remotos.
## Chamado pelo hub_world no _process(delta).
func update_remote_nodes(delta: float) -> void:
	for id in _remote_nodes.keys():
		if NetworkManager.remote_players.has(id):
			var state: Dictionary = NetworkManager.remote_players[id]
			(_remote_nodes[id] as RemoteCharacter).follow(state["pos"], str(state.get("anim", "")), delta)


## Reaplica trajes em todos os avatares (chamado quando ApiClient.outfits_changed é emitido).
func apply_outfits() -> void:
	for id in _remote_nodes.keys():
		(_remote_nodes[id] as RemoteCharacter).wear(str(NetworkManager.remote_players.get(id, {}).get("outfit", "")))
