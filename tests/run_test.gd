extends SceneTree
## Roda um teste sem cena própria: godot --headless --script res://tests/run_test.gd -- res://tests/x_test.gd
## O teste é um Node que chama get_tree().quit(código) quando termina.

const TIMEOUT_SECONDS := 90.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Informe o caminho do teste depois de --")
		quit(2)
		return
	var path: String = args[0]
	var scene_path := path.get_basename() + ".tscn"
	var node: Node = null
	if ResourceLoader.exists(scene_path):
		node = (load(scene_path) as PackedScene).instantiate()
	else:
		var script := load(path) as Script
		if script == null:
			push_error("Não consegui carregar o teste: %s" % path)
			quit(2)
			return
		node = script.new()
	root.add_child.call_deferred(node)
	create_timer(TIMEOUT_SECONDS).timeout.connect(func() -> void:
		push_error("Tempo esgotado: %s" % path)
		quit(3))
