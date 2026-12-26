# Combate e equilíbrio

## O dano de um golpe seu

1. Dano da magia ou do golpe básico.
2. Vezes 1 mais a soma de:
   - 2% por ponto de ataque dos equipamentos;
   - 1% por ponto de habilidade ("+1 habilidade");
   - o bônus de dano das peças e dos encantamentos.
3. Vezes o bônus de dano dos talentos e, depois, o do ataque treinado ([até +25%](SISTEMAS.md#pontos-de-treino)).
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

Toda fase começa só com o golpe da arma. A barra azul enche com o que os monstros soltam; cheia, abre a escolha e sobe o nível da partida. São sempre três cartas, e todas são magias. Quando as aprendidas não completam as três, entram magias novas, mesmo com os espaços cheios ou antes do nível delas.

- **Ataque:** 4 espaços (5 com o talento Grimório Ampliado).
- **Suporte:** 4 espaços. As dez magias são as mesmas para todas as vocações. Só aparece depois da primeira magia de ataque.

| Suporte | Com 1 estrela | Com todas as estrelas |
|---|---|---|
| Exura | Cura 6% da vida a cada 6 s, com a vida abaixo de 70% | 9,6% a cada 3 s |
| Utito Tempo | +20% de dano | +100% |
| Utamo Tempo | 20% menos dano recebido | 67% menos |
| Utani Hur | +2% de velocidade | +10% |
| Utura | +50% da recuperação natural | +100% |
| XP Boost | +8% de experiência na barra da partida | +30% |
| Auto Loot | Recolhe de 50% mais longe | De mais de 11 vezes mais longe |
| Wealth Duplex | 2% de chance de cada item cair em dobro | 10% |
| Utevo Res | Um companheiro que fere em 30 a cada 1,5 s | 30% mais dano, 10% mais rápido |

Fora a Exura e o companheiro, todas ficam **sempre ativas**: valem assim que são escolhidas. As contas:

- **Utamo Tempo:** cada estrela tira 20% do que ainda sobra. Cinco vezes 20% do total seria não levar dano nenhum.
- **Utura:** a recuperação natural é 1% da vida por segundo (`abilities/base/spell_boons.gd`).
- **Wealth Duplex:** o jogo diz quantas estrelas foram aprendidas, o servidor sorteia e nunca passa de 10% (`LOOT_RULES.fortune`). Não vale na caça offline.

### Campos físicos

Cada vocação tem um: **Utori Kor**, **Utori San**, **Utori Pox** e **Utori Mort**. Ele anda com você e fere quem está perto uma vez por segundo. Fica sempre ligado, sem recarga, e abre na hora em que ganha uma estrela de área. O desenho é um redemoinho do tamanho exato da área que fere: vermelho no Cavaleiro, dourado no Paladino, escuro no Feiticeiro e verde no Druida. Ocupa um espaço de ataque e vale o mesmo nas quatro: 14 de dano numa área de 72 no começo; com 4 estrelas, 20% mais dano e 20% mais área.

### Supremas

A quinta estrela de um ataque é a suprema dele. Com 4 estrelas **e o suporte certo** aprendido, ela vem sempre na primeira carta da escolha, de moldura dourada, e toma o lugar do ataque sem gastar outro espaço. Os outros suportes vão até a quinta estrela da lista.

| Suporte que pede | Cavaleiro | Paladino | Feiticeiro | Druida |
|---|---|---|---|---|
| Utito Tempo | Exori → **Exori Gran** | Exori Mas San → **Exori Gran Mas San** | Exevo Vis Lux → **Exevo Gran Vis Lux** | Exevo Frigo Hur → **Exevo Gran Frigo Hur** |
| XP Boost | Exori Amp Kor → **Exori Gran Amp Kor** | Exevo Tempo Mas San → **Exevo Tempo Gran Mas San** | Exevo Gran Mas Flam → **Exevo Ultra Mas Flam** | Exevo Ulus Tera → **Exevo Gran Ulus Tera** |
| Exura | Exori Hur → **Exori Gran Hur** | Exori San → **Exori Gran San** | Exori Vis → **Exori Gran Vis** | Exori Frigo → **Exori Gran Frigo** |
| Auto Loot | Exori Ico → **Exori Gran Ico** | Exori Con → **Exori Gran Con** | Exori Flam → **Exori Gran Flam** | Exori Tera → **Exori Gran Tera** |
| Utamo Tempo | Exori Mas → **Exori Gran Mas** | Exevo Mas San → **Exevo Gran Mas San** | Exevo Gran Mas Vis → **Exevo Ultra Mas Vis** | Exevo Gran Mas Frigo → **Exevo Ultra Mas Frigo** |
| Utani Hur | Exori Min → **Exori Gran Min** | Exori Min → **Exori Gran Min** | Exori Mort → **Exori Gran Mort** | Exori Moe Ico → **Exori Gran Moe Ico** |
| Utura | Utori Kor → **Utori Gran Kor** | Utori San → **Utori Gran San** | Utori Mort → **Utori Gran Mort** | Utori Pox → **Utori Gran Pox** |

O companheiro também tem a sua, para todos: Utevo Res com 4 estrelas + Wealth Duplex → **Utevo Gran Res**.

O dano é o da lista de magias. A recarga e a área a lista não traz: aqui valem perto de 100 de dano por segundo num grupo ou 200 num inimigo só, para nenhuma ser a única que presta.

### De onde vêm os números

`tools/content/data/tibia_spells_support.json` guarda a lista; `tools/content/support_and_supremes_from_zip.py` escreve os `.tres` e as magias de cada vocação, e tem numa tabela cada número que a lista não diz. Mudou algo lá? Rode ele, depois `tools/content/build_support_and_supremes_migration.py` e o catálogo. A aparência de cada uma fica em `abilities/base/spell_looks.gd`.

Só existem as magias das duas listas: as curas e os reforços antigos (Exura Ico, Utori Con, Exeta Res e outros) saíram do jogo. A arena de duelos usa a Exura e o Utamo Tempo.

### Ícones das magias

São os 64 da lista de magias. Para trocar algum, ponha as imagens novas numa pasta com os mesmos nomes de arquivo e rode `python3 tools/ui_art/import_spell_icons.py <pasta>`. Eles são de outro site e precisam ser trocados antes das lojas ([Publicar o jogo](PUBLICACAO.md#o-que-falta-para-as-lojas)).

## Corações

Você entra na fase com 2 corações. Ao cair, perde um e volta na hora com a vida cheia, com os monstros de perto derrubados. Sem corações, ainda pode voltar uma vez pagando gemas. O código está em `world/arena/stage_lives/stage_lives.gd`.

## Elementos

Físico, fogo, energia, gelo, terra, luz e morte.

- **Magias:** cada uma tem o seu.
- **Golpe básico:** usa o elemento da arma, nas quatro vocações; a cor do golpe mostra qual é. Arma sem elemento bate com físico. No arco e na besta, o da flecha ou do virote.
- **Monstros:** 15% menos dano do elemento que resistem, 15% mais do que temem.
- **Chefes:** 30% menos do que resistem, 15% mais do que temem.
- **Seus equipamentos:** a proteção das peças soma por elemento, até 30%. Algumas peças aumentam o dano de outro elemento.

As naturezas ficam em `entities/enemies/components/enemy_nature.gd`; as dos chefes, em `entities/bosses/data/`. Listas em [Monstros](catalogo/monstros.md) e [Chefes](catalogo/chefes.md).

## Sua defesa

A armadura tira uma parte do golpe do monstro, nunca mais que metade. A defesa treinada tira depois até 15% do que sobrou. A vida cresce 1% da vida inicial da vocação por nível.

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
- Cada passo de treino dá +0,5% de ataque ou +0,3% de defesa.
- A defesa corta 50% do valor dela contra o Cavaleiro, 45% contra o Paladino e 42% contra Feiticeiro e Druida.
- A proteção por elemento vale um quarto. Inteira, ela decidia quase todos os duelos.
- 8% de chance de golpe crítico, com 1,5 vez o dano.
- Na arena a vida é 2,5 vezes maior, para a luta durar.

## O que avisa quando algo desequilibra

| Teste | Confere |
|---|---|
| `tests/elements_test.gd` | Nenhuma vocação ganha muito mais com os elementos de uma fase ou chefe |
| `tests/basic_attack_test.gd` | O golpe de cada vocação sai com o elemento do que ela segura |
| `tests/stage_spells_test.gd` | Sempre três cartas, estrelas e supremas |
| `tests/stage_balance_test.gd` | Força dos monstros de cada fase |
| `tibia-back-end/tests/balance.test.ts` | Nos duelos, nenhuma vocação passa dos limites de vitórias |
