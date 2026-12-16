# Prefabs e tiles reutilizáveis

Tudo aqui é arte original, desenhada por script (nada copiado).

## Tiles: `world/tiles/`
- `terrain_tileset.tres`: TileSet de 16 px com 21 terrenos (areia, água, tábuas, basalto, lava, musgo, trilha, nuvens, pedra do céu, grama, calçada, piso e parede de pedra...), 4 variações de cada.
- Terrenos sólidos (água, lava, céu, paredes) já têm colisão na camada 1: o jogador, os monstros e o sorteio de spawn os tratam como parede.
- Cada tile guarda o nome do terreno no dado `terrain`.
- `terrains.json` diz a linha de cada terreno no atlas e se é sólido.
- No editor: crie um `TileMapLayer`, escolha `terrain_tileset.tres` e pinte.

## Prefabs: `world/prefabs/props/`
- 60 objetos (`<nome>.tscn`): palmeira, cacto, tenda, caixote, barril, poste do cais, âncora, bigorna, braseiro, obsidiana, cogumelos, cristal, obelisco, estandarte, árvore, lampião, vela, fonte, estátua...
- Cada um é um `Node2D` com o script `prefab_prop.gd`: o pé fica na posição do nó, então ele se ordena em Y como as criaturas.
- `Solid` (quando existe) bloqueia passagem na camada 1.
- Luz e balanço ao vento vêm de propriedades exportadas (`light_color`, `light_flicker`, `sway`), que dá para mudar no Inspector.
- `catalog.json` lista todos, com tamanho e se são sólidos.
- No editor: arraste o `.tscn` para dentro de um nó com Y-sort (o `Entities` de uma fase ou a cidade).

## Como refazer
```
python3 tools/world/build_tileset.py
python3 tools/world/build_prefabs.py
python3 tools/world/build_wild_stages.py
python3 tools/world/build_church_stages.py
```
As fases novas (`world/stages/wild/layouts/*.json`) guardam só a grade de tiles e onde cada prefab fica; `church_stage.gd` monta tudo ao abrir a fase.
