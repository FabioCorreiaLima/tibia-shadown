extends Node
## Deixa o jogo num tamanho confortável em qualquer janela.
##
## A resolução base do projeto (432x960) foi feita para celular em pé.
## - Tela deitada ou quase quadrada (computador, navegador): a altura base
##   passa a ser 720, então telas, textos e o mundo ficam ~33% maiores.
## - Celular em pé: a largura manda. No navegador do celular as barras de
##   endereço e de baixo comem altura (sobra uns 390x660), e com a altura
##   fixa em 960 o jogo encolhia para caber, deixando as janelas pequenas e
##   com sobra dos lados. Agora a altura base acompanha a proporção da tela,
##   então o jogo ocupa sempre a largura inteira; o piso MIN_PORTRAIT_HEIGHT
##   evita telas baixas demais para as janelas.

const BASE_WIDTH := 432
const PORTRAIT_HEIGHT := 960
const MIN_PORTRAIT_HEIGHT := 640
const LANDSCAPE_HEIGHT := 720
## A partir de quanto a janela é "em pé" (altura / largura).
const PORTRAIT_RATIO := 1.2


func _ready() -> void:
	get_tree().root.size_changed.connect(_apply)
	_apply()


## Altura base para uma janela deste tamanho (em pixels da tela).
static func base_height_for(window_size: Vector2) -> int:
	var ratio := window_size.y / window_size.x
	if ratio < PORTRAIT_RATIO:
		return LANDSCAPE_HEIGHT
	return clampi(roundi(BASE_WIDTH * ratio), MIN_PORTRAIT_HEIGHT, PORTRAIT_HEIGHT)


func _apply() -> void:
	var root := get_tree().root
	var window_size := Vector2(root.size)
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return
	var target := Vector2i(BASE_WIDTH, base_height_for(window_size))
	if root.content_scale_size != target:
		root.content_scale_size = target
