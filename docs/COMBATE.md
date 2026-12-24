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

A vida e o golpe saem do nível da fase, não do seu:

- Vida média: 16 × (1 + 8% por nível da fase acima do 1).
- Golpe médio: 1,3 × (1 + 4% por nível da fase acima do 1).

Dentro da fase, um monstro vale de metade a 2,5 vezes a média (`world/stages/stage_balance.gd`). Chefes têm números próprios; a meta é uma luta de 20 a 45 segundos.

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
