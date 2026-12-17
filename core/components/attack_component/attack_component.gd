class_name AttackComponent
extends Node
## Um ataque do dono. Quem manda atacar (uma habilidade, a entrada, a IA) pede
## aqui, e o resto da entidade reage pelos sinais: a animação toca, o estado
## muda. A conta do dano continua no DamageCalculator.

## O ataque começou (ou recomeçou) em direção a uma posição do mundo.
signal attack_started(target_position: Vector2)
## O ataque terminou: a animação acabou, ou não havia animação.
signal attack_finished

var attacking: bool = false
var target_position: Vector2 = Vector2.ZERO


## Pede um ataque. Pedir de novo durante um ataque o recomeça, virado para o
## alvo novo, como as habilidades sempre fizeram.
func request_attack(at_position: Vector2) -> void:
	attacking = true
	target_position = at_position
	attack_started.emit(at_position)


## Dá o ataque por terminado. Sem ataque em andamento, não faz nada.
func finish_attack() -> void:
	if not attacking:
		return
	attacking = false
	attack_finished.emit()
