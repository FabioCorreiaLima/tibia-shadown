# Combate e equilíbrio

## O dano de um golpe seu

1. Dano da magia ou do golpe básico.
2. Vezes 1 mais a soma de:
   - 2% por ponto de ataque dos equipamentos;
   - 1% por ponto de habilidade ("+1 habilidade");
   - o bônus de dano das peças e dos encantamentos.
3. Vezes o bônus de dano dos talentos.
4. Vezes a resistência do inimigo ao elemento.
5. Nas magias, menos a defesa do inimigo. Ela e a resistência nunca tiram mais que metade de um golpe no chefe.

Contas em `core/combat/damage_calculator.gd` e `autoload/player_inventory.gd`.

## O que aparece na tela

- Todo golpe mostra o dano sobre o inimigo, na cor do elemento. No personagem, `-` vermelho é vida perdida e `+` verde é vida recuperada.
- A barra de vida do personagem e a do chefe vão do verde ao amarelo e ao vermelho.
- As **Estatísticas** (na pausa e no fim da caçada) somam o dano de cada magia, os abates e quem mais feriu. São só para o jogador ver: o pagamento é conta do servidor. Quem conta é `world/arena/hunt_statistics/hunt_statistics.gd`.

## Sons

Cada elemento tem o seu material (fogo crepita, gelo racha, terra desaba) e cada jeito de lançar, o seu tamanho: tiro, área em volta ou onda. O golpe, a morte do monstro e a sua dor têm som próprio. Quem escolhe e o volume de cada um: `core/audio/combat_sfx.gd`. Quem mistura as gravações: `tools/audio/build_combat_sfx.py`.

## Magias na fase

Toda fase começa só com o golpe da arma. A barra azul enche com o que os monstros soltam; cheia, abre a escolha e sobe o nível da partida.

- **Ataque:** 4 espaços (5 com o talento Grimório Ampliado).
- **Suporte:** 2 espaços, iguais para todas as vocações. Só aparece depois da primeira magia de ataque.

| Suporte | No começo | Com 5 estrelas |
|---|---|---|
| Exura Ico, San, Vita, Sio | 4 a 6% da vida a cada 4 a 6 s | 50% mais cura, 1 s a menos de recarga |
| Exura Med Ico, Gran San, Gran Mas Res, Utura Sio | 10 a 12% da vida a cada 10 a 12 s | 50% mais cura, 2 s a menos de recarga |
| Utito, Utamo, Utori | Dano, defesa ou velocidade por 7 a 10 s | 40% mais forte, 1 s a mais e 2 s a menos de recarga |

Toda cura vale 1% da vida por segundo de recarga, para nenhuma vocação se curar mais que as outras. Ela sai sozinha com a vida abaixo de 70%; o reforço, com um inimigo perto. Os números estão em `abilities/spells/<vocação>/` e as contas em `abilities/base/spell_growth.gd`.

### Campos físicos

Cada vocação tem um: **Lâminas em Volta**, **Círculo de Flechas**, **Espinhos do Chão** e **Punhos de Força**. Ele anda com você e fere quem está perto uma vez por segundo. Ocupa um espaço de ataque e vale o mesmo nas quatro: 14 de dano numa área de 72 no começo; com 5 estrelas, 40% mais dano e 30% mais área.

### Supremas

Com uma magia de ataque em 5 estrelas e qualquer magia de suporte aprendida, a suprema dela vem sempre na primeira carta da escolha, de moldura dourada. Ela toma o lugar daquele ataque, sem gastar outro espaço, e não tem estrelas. São duas por vocação, com a mesma força nas quatro:

| Vocação | 180 de dano a cada 2 s, área 140 | 320 de dano a cada 4 s, área 160 |
|---|---|---|
| Cavaleiro | Exori → Furacão de Aço (físico) | Exori Mas → Terra Partida (terra) |
| Paladino | Exori Mas San → Juízo de Luz (luz) | Exori Con → Chuva de Flechas (físico) |
| Druida | Exevo Frigo Hur → Era do Gelo (gelo) | Exevo Ulus Tera → Fúria da Mata (físico) |
| Feiticeiro | Exevo Vis Lux → Tempestade Sombria (energia) | Exori Mort → Colheita de Almas (físico) |

Cada vocação tem uma suprema física e uma de elemento: assim a resistência dos monstros pesa igual para todas (`tests/elements_test.gd` confere).

Para criar outra: um `.tres` como os das magias, com `evolves_from` apontando para o ataque, mais a linha dela em `abilities/base/spell_looks.gd`.

## Corações

Você entra na fase com 2 corações. Ao cair, perde um e volta na hora com a vida cheia, com os monstros de perto derrubados. Sem corações, ainda pode voltar uma vez pagando gemas. O código está em `world/arena/stage_lives/stage_lives.gd`.

## Elementos

Físico, fogo, energia, gelo, terra, luz e morte.

- **Magias:** cada uma tem o seu.
- **Golpe básico:** usa o elemento da arma. No arco e na besta, o da flecha ou do virote.
- **Monstros:** 15% menos dano do elemento que resistem, 15% mais do que temem.
- **Chefes:** 30% menos do que resistem, 15% mais do que temem.
- **Seus equipamentos:** a proteção das peças soma por elemento, até 30%. Algumas peças aumentam o dano de outro elemento.

As naturezas ficam em `entities/enemies/components/enemy_nature.gd`; as dos chefes, em `entities/bosses/data/`. Listas em [Monstros](catalogo/monstros.md) e [Chefes](catalogo/chefes.md).

## Sua defesa

A armadura tira uma parte do golpe do monstro, nunca mais que metade. A vida cresce 1% da vida inicial da vocação por nível.

## Força dos monstros

Eles vêm de dois em dois, cada vez mais rápido: cerca de 800 por caçada. Quem muda essa quantidade (`GROUP` em `managers/enemy_manager.gd`) precisa mudar junto a força deles e o que o servidor paga por monstro.

A vida e o golpe saem do nível da fase, não do seu:

- Vida média: 7 × (1 + 8% por nível da fase acima do 1).
- Golpe médio: 0,45 × (1 + 4% por nível da fase acima do 1).

Dentro da fase, um monstro vale de metade a 2,5 vezes a média (`world/stages/stage_balance.gd`). Chefes têm números próprios; a meta é uma luta de 20 a 45 segundos.

## Monstro furioso

Monstro que fica vivo muito tempo se enfurece, em até 3 passos:

| Passo | Borda | Dano | Velocidade |
|---|---|---|---|
| 1 | amarela | +20% | +10% |
| 2 | laranja | +40% | +20% |
| 3 | vermelha | +60% | +30% |

Cada passo leva 20 segundos para os monstros do começo da caçada, quando você só tem a arma, e vai baixando até 8 segundos para os que chegam depois de 2 minutos, quando as magias já derrubam quase todos em menos que isso. Vale para o golpe, o tiro e o toque. Chefes não se enfurecem assim. Os números estão em `entities/enemies/components/enemy_rage.gd`.

## Lutas entre jogadores

- O ataque vem do nível, dos equipamentos, da forja, da raridade e dos encantamentos. Cada ponto de habilidade vale 1 de ataque.
- A defesa corta 50% do valor dela contra o Cavaleiro, 45% contra o Paladino e 42% contra Feiticeiro e Druida.
- A proteção por elemento vale um quarto. Inteira, ela decidia quase todos os duelos.
- 8% de chance de golpe crítico, com 1,5 vez o dano.
- Na arena a vida é 2,5 vezes maior, para a luta durar.

## O que avisa quando algo desequilibra

| Teste | Confere |
|---|---|
| `tests/elements_test.gd` | Nenhuma vocação ganha muito mais com os elementos de uma fase ou chefe |
| `tests/stage_balance_test.gd` | Força dos monstros de cada fase |
| `tibia-back-end/tests/balance.test.ts` | Nos duelos, nenhuma vocação passa dos limites de vitórias |
