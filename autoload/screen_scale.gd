extends Node
## Deixa o jogo num tamanho confortável em qualquer janela.
##
## A resolução base do projeto (432x960) foi feita para celular em pé. Numa
## tela deitada (computador, navegador) a altura 960 manda: o Godot encolhe
## tudo para caber e o jogo fica pequeno, só dá para ler com zoom.
## Aqui, quando a janela é deitada ou quase quadrada, a altura base passa a
## ser 720, então telas, textos e o mundo ficam ~33% maiores. No celular em
## pé nada muda.

const BASE_WIDTH := 432
const PORTRAIT_HEIGHT := 960
const LANDSCAPE_HEIGHT := 720
## A partir de quanto a janela é "em pé" (altura / largura).
const PORTRAIT_RATIO := 1.2


func _ready() -> void:
	get_tree().root.size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var root := get_tree().root
	var window_size := Vector2(root.size)
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return
	var height := PORTRAIT_HEIGHT
	if window_size.y / window_size.x < PORTRAIT_RATIO:
		height = LANDSCAPE_HEIGHT
	var target := Vector2i(BASE_WIDTH, height)
	if root.content_scale_size != target:
		root.content_scale_size = target
