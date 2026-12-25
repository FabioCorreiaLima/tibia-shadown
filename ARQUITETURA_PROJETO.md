# Arquitetura do projeto

## 1. Ideia geral

O jogo tem duas partes: o projeto Godot, que mostra tudo e lê o que o jogador faz, e
`tibia-back-end/`, que decide o que vale (nível, ouro, itens, posições, prêmios) e guarda no banco.

Toda criatura herda de `EntityBase` e é feita de componentes pequenos (vida, mana, atributos,
movimento, animação, ataque). O jogador é `PlayerBase` → `Player`; os monstros, `EnemyBase` →
`StageEnemy`; os chefões, `EnemyBase` → `BossBase`. Vocações, magias, fases e chefões são dados
(`Resource` ou JSON), separados do código.

As regras do jogo ficam em arquivos só de regras, sem tela nem rede: `GearStats` e `ItemQuality`
no jogo; `*-rules.ts`, `loot-odds.ts`, `run-experience.ts` e `fighter-stats.ts` no servidor.

## 2. Mapa de pastas

Desde 15/12/2026 o projeto é organizado por tipo de coisa. Cada pasta junta
as cenas, scripts, dados, sprites e animações do mesmo assunto.

| Pasta | O que tem |
|---|---|
| `entities/player/` | Tudo do jogador: `base/` (PlayerBase, VocationData), `scenes/` (cena do jogo e controles), `stats/`, `vocations/` (um `.tres` por vocação), `classes/` (tela de seleção), `animations/` (SpriteFrames por vocação) e `sprites/`. |
| `entities/enemies/` | Monstros comuns: `base/` (EnemyBase, StageEnemy), `scenes/` (um script por jeito de monstro e os projéteis), `components/` (perfil de ataque e tamanho), `data/enemy_roster.json` (a lista de monstros), `animations/` e `sprites/`. |
| `entities/bosses/` | Chefões: `base/` (BossBase, BossData, BossPhaseData), `data/` (um `BossData` por chefão), `data/phases/` (fases), `animations/`, `sprites/`, `portraits/` e `boss_registry.gd`. |
| `entities/npcs/` | Moradores da cidade: `animations/` (SpriteFrames e folhas) e `portraits/` (rosto do diálogo). Quem são e onde ficam está em `world/town/data/hub_layout.json`. |
| `items/` | `item_database.gd` (os itens), `item_icons.gd` (as figuras, paradas ou animadas), `item_quality.gd` (raridade de cada peça), `gear_stats.gd` (o que o equipamento vestido dá), `data/items.json` e as figuras separadas em `weapons/`, `equipment/` e `consumables/`; `pickups/` tem o frasco de experiência. |
| `abilities/` | `base/` (`SpellData`; `StageSpellBook`, as magias da caçada; `SpellGrowth`, o que cada estrela dá; `SpellText`, os textos; `SpellEffect`, a magia lançada; `SpellLooks` e `SpellVisuals`, a aparência), `spells/` (magias das vocações, `enemies/` e `bosses/`), `scenes/` (efeitos em cena), `talents/`, `upgrades/`, `icons/` e `projectiles/`. |
| `world/` | `town/` (cidade online, mapa e dados), `arena/` (cena principal de caçada), `duel_arena/` (luta ao vivo entre dois jogadores), `raid_arena/` (o chefe da invasão), `stages/` (uma cena por fase, `stage_registry.gd` e `profiles/`), `objects/` (lojas, portas, baú) e `tiles/`. |
| `ui/` | `scenes/` e `scripts/` das telas, `art/` (molduras, botões, fontes e imagens) e `theme/`. |
| `effects/` | `sprites/`, `scenes/` e `shaders/` de efeitos visuais. |
| `audio/` | Músicas e sons. |
| `core/` | `entity_base.gd`, `components/` (vida, dano, hit flash e os componentes de uma pasta cada: stats, mana, barra de vida, entrada, movimento, animação e ataque), `camera/` e utilidades. |
| `managers/` | Gerentes da partida: inimigos, tempo, experiência e upgrades. |
| `autoload/` | Autoloads registrados em `project.godot` (rede, save, inventário, classes, chat). |
| `data/` | Folhas de origem dos itens e a árvore de talentos (`data/talents/`). |
| `tools/` | Scripts Python que geram arte e dados (itens, mapa da cidade, personagens, chefões). |
| `tests/` | Testes automáticos do jogo. |
| `third_party/` | Pacotes de arte baixados, guardados como vieram. |
| `tibia-back-end/` | API e servidor online (Node). |

Para gerar a arte de novo, rode na raiz do projeto:

- `python3 tools/sprites/build_character_frames.py` (vocações e moradores)
- `python3 tools/sprites/build_boss_data.py` (magias, fases e dados dos chefões)
- `python3 tools/sprites/build_boss_frames.py` (aparência dos chefões; rode depois dos scripts de dados)
- `python3 tools/items/build_items_from_sheet.py` (itens e lojas)
- `python3 tools/sprites/build_mob_sheets.py <pasta das imagens> <pasta dos pacotes>` (cultistas, vampiros, magos e três chefões, nas quatro direções)
- `python3 tools/sprites/build_puppet_mobs.py` (lobo, esqueletos, magos, louva-a-deus, dragões, ursos polares, orcs, anões, elfos, formiga gigante, feras de chifres, slimes, golens, chacais, o povo do mar, os chefes com desenho próprio, o Cavaleiro, o Paladino e os trajes desenhados). Os desenhos ficam em `tools/sprites/stills/`, feitos da imagem recebida por `python3 tools/sprites/native_pixels.py`; cada monstro tem sua classe em `tools/sprites/puppet_mobs/`, que diz a ordem dos desenhos e anima o que não veio pronto
- `python3 tools/sprites/build_effect_sheets.py <pasta dos pacotes>` (efeitos das magias)
- `python3 tools/sprites/build_painted_spells.py <pasta das imagens>` (golpes das magias desenhados no GPT: cortes, flechas, chão quebrado, caveira e outros; as imagens ficam fora do git)
- `python3 tools/ui_art/build_field_and_supreme_icons.py` (ícones dos campos físicos e das supremas, recortados dos golpes acima; rode depois deles)
- `python3 tools/world/build_pack_stages.py <pasta dos pacotes>` (Bosque das Ruínas, Templo em Ruínas, Terra dos Mortos e Terra Amaldiçoada; depois rode `build_stage_previews.gd`)
- `python3 tools/world/build_sunken_temple.py <pasta das três imagens>` (Templo Submerso: salões, pontes, paredes e luz pintados numa imagem só, e os objetos; depois rode `build_stage_previews.gd`)

Os scripts de pacotes e de imagens leem os originais já abertos, que ficam fora do git: as
licenças deixam usar a arte no jogo, não republicar os pacotes (`licenses/pacotes_de_arte.md`).
- `python3 tools/world/build_hub_map.py <pasta com os desenhos>` (cidade: chão, casas, objetos e moradores)

## 3. Classes e fluxo de execução

### `EntityBase`

Herda de `CharacterBody2D` e é a base de jogador, monstros e chefões. Não guarda
números próprios; junta componentes e oferece atalhos para eles:

| Peça | Onde | O que guarda |
|---|---|---|
| `HealthComponent` | filho da cena (`core/components/health_component.gd`) | Vida, cura e morte. Quando a cena tem um, `current_health` e `base_max_health` leem e escrevem nele. Sem ele, a vida fica na própria `EntityBase`. |
| `StatsComponent` | criado pela `EntityBase` (`core/components/stats_component/`) | Defesa, velocidade, multiplicadores de dano e de movimento, resistências por elemento e buffs de magia. |
| `ManaComponent` | criado pela `EntityBase` (`core/components/mana_component/`) | Mana, gasto, recuperação e regeneração por segundo. |
| `StateMachine` | criada pela `EntityBase` (`core/state/state_machine.gd`) | Parado, andando, atacando, atordoado, morto. Morto não muda mais. |
| `HealthBarComponent` | criado pela `EntityBase` quando a cena tem um nó `HealthBar` (`core/components/health_bar_component/`) | Desenha a barra de vida acima da entidade. |
| `DamageCalculator` | funções estáticas (`core/combat/damage_calculator.gd`) | A conta única de dano: defesa, resistência ao elemento, multiplicador e crítico. |

`take_damage(dano, elemento)` passa pelo `DamageCalculator` e depois chama
`apply_damage`, que tira da vida o que sobrou. `heal()`, `spend_mana()`,
`restore_mana()` e `apply_spell_buff()` repassam para o componente certo. Os
sinais `health_changed` e `entity_died` continuam na `EntityBase`.

Os nomes de grupo ficam em `core/groups.gd` (`Groups.PLAYER`, `Groups.ENEMY`,
`Groups.ENTITIES_LAYER`...). Use a constante em vez do texto.

O autoload `GameEvents` é o barramento de eventos do jogo. Além dos sinais de
experiência, melhoria, dano no jogador e monstro morto, ele avisa
`player_spawned(jogador)`, `player_died`, `stage_started(cena)`,
`stage_cleared(cena)` e `enemy_died(monstro, dados)`, que diz qual monstro morreu
e leva o `EnemyData` (ou `BossData`) dele.

Os recursos de dados (`VocationData`, `SpellData`, `EnemyData`, `BossData`,
`BossPhaseData`) herdam de `GameData` (`core/data/game_data.gd`), que dá a todos
`id`, `display_name`, `get_id()`, `to_dict()` e `from_dict()`. É assim que os
dados vão poder vir da API nas próximas fases.

### `PlayerBase` e `VocationData`

`PlayerBase` aplica atributos, animações e lista de magias de `VocationData` e
liga as peças que todo jogador tem (veja os componentes abaixo). O `Player` da
cena herda dessa classe e guarda só o que é da cena: a classe escolhida, os
bônus de talento e equipamento, o dano por contato e as melhorias da partida.
O `ClassManager` disponibiliza as quatro vocações; suas entradas em
`entities/player/classes/` apontam para os Resources em
`entities/player/vocations/`.

#### Componentes do jogador

Cada componente fica na própria pasta de `core/components/`, só com script, e a
`PlayerBase` cria os quatro por código, como a `EntityBase` faz com a vida e a
mana. Eles não se conhecem: falam por sinais, e a `PlayerBase` liga um no outro
em `_setup_components()`.

| Componente | O que faz | Sinais |
|---|---|---|
| `InputComponent` (`core/components/input_component/`) | Lê teclado e joystick virtual; é a única peça do jogador que lê o `Input`. Com `control_movement` desligado a `PlayerBase` não o cria (`input` fica nulo). | `move_requested(direção)`, `dash_requested`, `attack_requested(posição)` |
| `MovementComponent` (`core/components/movement_component/`) | Aceleração, velocidade máxima, dash (0,4 s, depois 0,2 s de recarga) e `move_and_slide`. A velocidade máxima vem do `StatsComponent`. | `moved(velocidade)`, `dashed(direção)`, `dash_finished` |
| `AnimationComponent` (`core/components/animation_component/`) | Escolhe a animação (parado, andando, ataque, machucado, dash) pelo lado e pelo estado, e espelha os sprites sem direções. | `animation_finished(nome)` |
| `AttackComponent` (`core/components/attack_component/`) | Guarda o ataque em andamento. Quem manda atacar (habilidade, entrada, IA) chama `request_attack(posição)`. | `attack_started(posição)`, `attack_finished` |

O caminho dos sinais: `move_requested` → `MovementComponent.set_direction`;
`dash_requested` → `MovementComponent.start_dash`; `moved` →
`AnimationComponent.play_movement` e o estado `MOVING` ou `IDLE`;
`attack_started` → `AnimationComponent.play_attack` e o estado `ATTACKING`; o
fim da animação de ataque chama `AttackComponent.finish_attack()`. O jogador
remoto (fase 7) e a IA dos monstros (fase 4) vão trocar o `InputComponent` por
outro emissor dos mesmos sinais.

Como a velocidade agora sai do `StatsComponent`, as magias de velocidade (por
exemplo Utito Tempo, +15%) passam a valer no movimento do jogador; antes ele lia
a velocidade de um `VelocityComponent` e ignorava esse bônus. Talentos,
equipamento e a melhoria `player_speed` mexem só no `StatsComponent`. O
`VelocityComponent` continua existindo, mas só para os monstros.

O dano por contato dos monstros continua no `Player` (1 de dano a cada 0,5 s, e
nenhum durante o dash) até a fase 4. As habilidades da partida continuam
atacando sozinhas e avisam o jogador por `play_attack(posição)`.

Para executar uma magia do novo sistema, `SpellCasterComponent` oferece
`cast_by_name("palavra mágica", alvo)` e `cast_spell(resource, alvo)`; isso
permite ligar depois a chamada a botão, input ou regra de IA, sem duplicar a
lógica do efeito.

### `SpellData` e `SpellCasterComponent`

`SpellData` contém palavra mágica, nome de exibição, custo, cooldown, dano,
cura, tipo de conjuração, elemento, cena do efeito, duração, área, velocidade
de projétil e modificadores temporários. Os tipos atuais são alvo, área, onda,
projétil, buff e stance; os elementos são físico, fogo, energia, gelo, terra,
sagrado e morte.

O caster valida Resource, cooldown e mana, resolve um alvo quando necessário,
instancia a cena configurada e passa os dados ao `SpellEffect`. Cura, buffs e
provocação (`exeta res`) usam os mesmos dados/componente.

### `EnemyBase` e `EnemyData`

`EnemyBase` aplica o Resource, procura um alvo do grupo configurado, persegue
dentro do alcance de aggro e tenta conjurar ataques dentro do alcance de ataque.
Em morte, emite `enemy_defeated` com a recompensa de experiência e instancia o
loot opcional.

`StageEnemy` é a base dos monstros comuns das fases: a vida (com o nível de perigo), andar até
o jogador e ficar em pé no tamanho certo. Dela vêm três jeitos de monstro:

- `AnimatedEnemy`: todos os de `enemy_roster.json`, com quatro direções e ataque próprio;
- `StripEnemy`: orc, demônio e monstro de sangue, que batem de perto e têm uma tira de figuras por movimento;
- `WalkingEnemy`: morcego, mago e o monstro básico, que machucam ao encostar.

Os monstros da lista (`AnimatedEnemy`) tiram as regras de ataque de
`EnemyAttackProfile` (`entities/enemies/components/enemy_attack_profile.gd`),
um perfil por família (`bushmage`, `skeleton`, `bossenemy`...): alcance,
intervalo, golpe/cipó/projétil conforme a distância, quadro da animação em que
o golpe acontece, animação de ataque, tiros extras, aparência e velocidade do
projétil, classe de tamanho e velocidade ao andar. O `AnimatedEnemy` fica só com o ciclo do monstro:
andar e virar, decidir atacar (`wants_to_attack`), acertar o golpe no quadro certo e tocar a animação. Para mudar como uma família ataca,
altere só o perfil; `tests/enemy_attack_profile_test.gd` guarda os números de
cada família.

O tamanho na tela não é um número por monstro: o perfil diz a classe (`size`:
`tiny`, `small`, `medium`, `large` ou `huge`; sem nada é `medium`, do tamanho do
jogador) e `EnemyFigure` (`entities/enemies/components/enemy_figure.gd`) mede o
desenho, ajusta a escala e põe os pés no chão. Ao morrer, monstros e chefões
deixam um `Corpse` (`effects/corpse/`): toca a animação de morte, se houver, e
se desfaz em pé, onde estava. `tests/enemy_figure_test.gd` confere todos os monstros.

### `BossBase`, `BossData` e fases

`BossBase` herda de `EnemyBase`. Escolhe fases conforme a fração de vida,
substitui a lista de magias e aplica multiplicadores de dano/velocidade. Emite
`phase_changed` e `boss_defeated`; o loot configurado é criado pelo fluxo comum
de morte de `EnemyBase`. Ordene as fases do maior para o menor
`minimum_health_fraction` (por exemplo: `1.0`, `0.65`, `0.3`).

## 4. Vocações e arquivos de magia

Os valores de dano/mana/cooldown podem ser alterados em cada Resource no
Inspector. Os caminhos abaixo são relativos a `res://`.

Cada vocação tem a sua pasta em `abilities/spells/<classe>/` (`knight`,
`paladin`, `sorcerer`, `druid`) com tudo da magia junto:

- `*.tres` — os dados da magia (`SpellData`);
- `icons/` — o ícone de 64 px de cada magia, mesmo nome do `.tres`;
- `effects/` — as folhas de animação em pixel art (quadros quadrados, 12 fps),
  geradas por `tools/sprites/spell_fx/build.py`.

`effects/sprites/spells/` guarda as folhas usadas por várias magias (tiros,
explosões, escudos e auras). No código, o nome começa com `fx/`.

`abilities/base/spell_looks.gd` diz qual efeito cada magia usa (projétil,
impacto, anel, movimento, aura, `shield` e `status`, que ficam no personagem enquanto a magia
dura). O movimento (`"pattern"`) de uma magia de área fica em `abilities/base/spell_patterns.gd`
(varrer, abrir, redemoinho, cair do céu, raios, cruz, espiral, explosão, crescer) e o que gira
em volta de um campo (`"orbit"`), em `abilities/base/spell_orbit.gd`: duas magias da mesma
classe nunca usam o mesmo movimento com o mesmo desenho, e `tests/spell_looks_test.gd` confere. Magia sem linha própria usa o efeito do seu elemento (`ELEMENT_LOOKS`), e
toda magia de dano ganha os toques do elemento (`TOUCHES`: clarão na saída do tiro,
sobra no chão, marca em quem foi ferido; a marca é só visual, não muda a regra).
`effects/pixel_effect.gd` toca as folhas; `effects/portal_effects.gd` cuida dos
portais, do raio de quem viaja e da chegada dos chefes. A cor do portal de cada
fase é a chave `"portal"` em `StageRegistry`.

A fase começa sem nenhuma magia: o personagem só tem o ataque da arma
(`abilities/scenes/bow_ability_controller/`), sozinho no inimigo mais perto. O
cavaleiro golpeia de perto, o paladino solta uma flecha, o feiticeiro e o druida
um tiro da varinha ou do cajado. As magias entram só quando o jogador escolhe
uma carta. A primeira magia da lista (`exori hur`, `exori san`, `exori vis`,
`exori frigo`) é um tiro em linha reta a cada 2 s.

As magias de ataque vêm da lista `tools/content/data/tibia_spells.json` (Tibia
Chronicles). Para mudar uma delas, edite o JSON ou as tabelas de
`tools/content/spells_from_zip.py` e rode, na raiz:

```
python3 tools/content/spells_from_zip.py              # .tres, ícones, listas e visuais
python3 tools/content/build_spells_zip_migration.py   # migração 024, desfazer e fixture
```

Tipos de lançamento: `area` (anel ao redor), `wave` (onda que cresce),
`projectile` (tiro), `chain` (acerta o alvo e salta `chain_jumps` vezes, 3 de
início, para o inimigo mais perto) e `grenade` (marca o chão e explode 3 s
depois). Dano = média da faixa da lista x 4.

As estrelas de power-up da lista são as melhorias de cada magia na fase: a
estrela 1 é aprender a magia, e cada escolha seguinte dá a próxima estrela, até
a 5. O texto das estrelas fica em `SpellData.power_ups` e o efeito das estrelas
2 a 5 em `SpellData.star_effects` (`damage`, `cooldown`, `projectiles`, `speed`,
`chain_hits`), somados sobre o valor base. O `spells_from_zip.py` lê esses
textos e para se encontrar uma frase que não conhece. Magias sem estrelas
(curas e buffs) continuam com as melhorias genéricas (+25% de dano, área, -1 s),
mas por enquanto não entram nas fases: lá só aparecem as magias da lista (com
estrelas), e as melhorias antigas (machado, bigorna, velocidade) saíram das
escolhas. As curas e buffs continuam nas listas das vocações para uso futuro.

Câmera das fases (`world/arena/main.tscn`, `GameCamera`): zoom 1,6 em tela
deitada (`landscape_zoom_vector`) e 1,3 com o celular em pé (`zoom_vector`).
Ela para nas bordas do mapa (`set_bounds`, chamado pelo `ChurchStage`).
Nos controles de toque das fases fica só o joystick: o pause é o do HUD e o
dash só aparece na cidade.

### Knight — `entities/player/vocations/knight.tres`

- `exori hur` — `abilities/spells/knight/exori_hur.tres`
- `exori` — `abilities/spells/knight/exori.tres`
- `exori amp kor` — `abilities/spells/knight/exori_amp_kor.tres`
- `exori ico` — `abilities/spells/knight/exori_ico.tres`
- `exori mas` — `abilities/spells/knight/exori_mas.tres`
- `exori min` — `abilities/spells/knight/exori_min.tres`
- `exura ico` — `abilities/spells/knight/exura_ico.tres`
- `exura med ico` — `abilities/spells/knight/exura_med_ico.tres`
- `exeta res` — `abilities/spells/knight/exeta_res.tres`
- `utito tempo` — `abilities/spells/knight/utito_tempo.tres`
- `utamo tempo` — `abilities/spells/knight/utamo_tempo.tres`

### Paladin — `entities/player/vocations/paladin.tres`

- `exori san` — `abilities/spells/paladin/exori_san.tres`
- `exevo mas san` — `abilities/spells/paladin/exevo_mas_san.tres`
- `exevo tempo mas san` — `abilities/spells/paladin/exevo_tempo_mas_san.tres`
- `exori con` — `abilities/spells/paladin/exori_con.tres`
- `exori mas san` — `abilities/spells/paladin/exori_mas_san.tres`
- `exori min paladin` — `abilities/spells/paladin/exori_min_paladin.tres`
- `exura san` — `abilities/spells/paladin/exura_san.tres`
- `exura gran san` — `abilities/spells/paladin/exura_gran_san.tres`
- `utori con` — `abilities/spells/paladin/utori_con.tres`
- `utori hur` — `abilities/spells/paladin/utori_hur.tres`

### Sorcerer — `entities/player/vocations/sorcerer.tres`

- `exori vis` — `abilities/spells/sorcerer/exori_vis.tres`
- `exevo gran mas flam` — `abilities/spells/sorcerer/exevo_gran_mas_flam.tres`
- `exevo gran mas vis` — `abilities/spells/sorcerer/exevo_gran_mas_vis.tres`
- `exevo vis lux` — `abilities/spells/sorcerer/exevo_vis_lux.tres`
- `exori flam` — `abilities/spells/sorcerer/exori_flam.tres`
- `exori mort` — `abilities/spells/sorcerer/exori_mort.tres`
- `exura vita` — `abilities/spells/sorcerer/exura_vita.tres`
- `utamo vita` — `abilities/spells/sorcerer/utamo_vita.tres`

### Druid — `entities/player/vocations/druid.tres`

- `exori frigo` — `abilities/spells/druid/exori_frigo.tres`
- `exevo frigo hur` — `abilities/spells/druid/exevo_frigo_hur.tres`
- `exevo gran mas frigo` — `abilities/spells/druid/exevo_gran_mas_frigo.tres`
- `exevo ulus tera` — `abilities/spells/druid/exevo_ulus_tera.tres`
- `exori moe ico` — `abilities/spells/druid/exori_moe_ico.tres`
- `exori tera` — `abilities/spells/druid/exori_tera.tres`
- `exura sio` — `abilities/spells/druid/exura_sio.tres`
- `exura gran mas res` — `abilities/spells/druid/exura_gran_mas_res.tres`
- `utito dru` — `abilities/spells/druid/utito_dru.tres`
- `utura sio` — `abilities/spells/druid/utura_sio.tres`

## 5. Criar conteúdo pelo Inspector

### Novo mob

1. Faça os desenhos e o `SpriteFrames` dele em `entities/enemies/animations/<família>.tres`
   (`tools/sprites/build_puppet_mobs.py` ou `build_mob_sheets.py`).
2. Acrescente uma entrada em `entities/enemies/data/enemy_roster.json`: `id`, `name`, `family`
   (a animação e o perfil de ataque), `nature` (o que resiste e o que o fere, em `EnemyNature`),
   vida, dano, experiência e `weight` (quanto mais, mais aparece).
3. Se ele não ataca como os outros, dê à família um perfil em
   `entities/enemies/components/enemy_attack_profile.gd`.
4. Ponha o `id` em `enemy_profile_ids` da fase, em `world/stages/profiles/<fase>.tres`.
   `StageBalance` ajusta a vida e o dano ao nível da fase.
5. No servidor, uma migração com o monstro e a lista do que ele solta (veja "Itens que caem nas fases").
6. Rode `tools/docs/build_catalog.gd` e os testes `elements`, `enemy_figure` e `stage_balance`.

### Novo boss

1. Duplique `entities/bosses/data/crowned_beholder.tres` e configure o nome, animação,
   atributos, resistências, ataques e loot.
2. Duplique/edite os Resources em `entities/bosses/data/phases/` para criar fases; ajuste o
   limite de vida e selecione as magias de cada fase.
3. Na cena da fase (`world/stages/`), atribua o novo Resource à propriedade `data_boss` do
   `EnemyManager`. A cena padrão é `entities/bosses/base/boss_base.tscn`; o boss
   aparece quando o tempo da fase acaba e a fase só termina quando ele morre.
4. Acrescente o caminho do novo `BossData` em `entities/bosses/boss_registry.gd`
   para ele aparecer no livro do Caçador Davi.

### Nova magia ou ajuste de uma magia

1. Duplique um `.tres` de `abilities/spells/` e atualize `spell_name`,
   `display_name`, custo, cooldown, dano/cura, tipo, elemento e área.
2. Mantenha `effect_scene` apontando para
   `abilities/base/spell_effect.tscn` para usar o efeito genérico, ou atribua uma
   cena própria com raiz `SpellEffect`.
3. Abra o `.tres` da vocação e adicione a nova magia à lista `spells`.
   `SpellCasterComponent` usa o Resource para validar e executar a conjuração.

## 6. Verificação

### Antes de abrir um PR

O GitHub roda os quatro primeiros itens em todo PR, e nada entra com algum deles falhando.

1. `python3 tools/ci/check_leftovers.py`: nenhum arquivo sem uso, órfão ou temporário, e nenhum código que ninguém chama.
2. `tools/ci/run_godot_tests.sh`: todos os testes do jogo.
3. `python3 tools/ci/lint_gdscript.py`: tipos e avisos dos scripts.
4. Em `tibia-back-end/`: `npm run typecheck` e `npm test`, com `TEST_DATABASE_URL` para testar também o SQL.
5. Telas novas vistas em pé (432x960) e deitadas (960x480).
6. Para cada pedido ao servidor, o que acontece se a resposta não chega, se o jogador fecha a janela antes dela, se toca duas vezes e se troca de personagem.
7. Migração nova: rodada junto com o desfazer num banco de teste, e `ESQUEMA_BANCO.md` atualizado.

### Teste de arquitetura

Execute o teste de arquitetura em modo headless:

```powershell
& "C:\caminho\para\Godot_v4.7.2-stable_win64.exe" --headless --scene "res://tests/architecture_smoke_test.tscn" --path "C:\caminho\para\o\projeto"
```

O teste verifica as quatro listas completas, cenas de efeito, dano de uma magia,
aplicação de `EnemyData` e transição de fase do boss.

Os componentes do jogador têm teste próprio: entrada, movimento e dash,
animação, ataque e a ligação deles na `PlayerBase` e na cena do jogador. Ele
termina com `PLAYER_COMPONENTS_TEST_PASSED`:

```
godot --headless --path . --audio-driver Dummy --script res://tests/player_components_test.gd
```

## 7. UI, telas e fluxo de navegação

### Telas disponíveis

| Cena | Caminho | Responsabilidade |
|------|---------|------------------|
| Login | `ui/scenes/LoginScreen.tscn` | Entrar, criar conta com o primeiro personagem, "Esqueci a senha" e "Lembrar-me" (persistido em `SaveManager`). Ícones em `ui/art/icons/`. A tela (`ui/scripts/login_screen.gd`) cuida do cartão e da troca de cena; cada formulário fica em `ui/scripts/login/`, com a base `LoginForm`. |
| Seleção de personagem | `ui/scenes/CharacterSelectScreen.tscn` | Lista os personagens da conta (lidos do servidor), entra na cidade com o escolhido ou cria outro. O cartão e o painel "Novo personagem" ficam em `ui/scripts/character_select/`. |
| Cidade | `world/town/hub_world.tscn` | Praça online com NPCs, portal das fases e a barra de Mochila, Personagem, Talentos e Chat. |
| Arena | `world/duel_arena/duel_arena.tscn` | Luta ao vivo entre dois jogadores: vida dos dois, relógio, ataque e quatro magias. |
| Arena da invasão | `world/raid_arena/raid_arena.tscn` | O chefe da invasão contra todos que entraram: vida dele, tempo que falta e quantos lutam. |
| Opções | `ui/scenes/options_menu.tscn` | Janela/cheia, volume SFX/Música. |
| Pausa | `ui/scenes/pause_menu.gd` | Retomar, Estatísticas, Opções, Sair para o menu (jogo pausado). |
| Fim de jogo | `ui/scenes/end_screen.tscn` | Vitória/derrota com tempo, abates e a grade de ganhos que o servidor pagou (`ui/scripts/hunt_end/hunt_gains.gd`). |
| Estatísticas da caçada | `ui/scripts/hunt_end/hunt_statistics_window.gd` | Dano de cada magia, abates e quem mais feriu. Abre no fim e na pausa; os números vêm do `HuntStatistics`. |
| **Perfil** | `ui/scenes/profile_screen.tscn` | Atributos do personagem (vida, mana, defesa, velocidade, nível, XP, classe equipada). |
| **Missões** | `ui/scenes/missions_screen.tscn` | Lista de missões com progresso e recompensa em moeda. |
| **Mercado** | `ui/scenes/shop_screen.tscn` | Itens compráveis (poções, impulso de XP) com débito da moeda do save. |
| **Mochila** | `ui/scenes/inventory_screen.tscn` | Inventário de itens com quantidade e descrição. O equipamento vestido fica em `ui/scripts/inventory/paperdoll.gd`. |
| **Catálogo de itens** | `world/town/item_catalog_window/` | Todos os itens, com busca, atributos e onde conseguir cada um (loja, monstro ou chefe, de `GET /stages/drops`). Aberto pelo Mercador Bruno e pelo Caçador Davi. |
| **Bestiário** | `world/town/bestiary_window/` | Chefões com vida, elemento e história, abertos pelo NPC da cidade. |

### Fluxo de navegação

```
LoginScreen → CharacterSelectScreen → hub_world.tscn (cidade)
hub_world.tscn
  ↳ Mochila    → inventory_screen.tscn
  ↳ Personagem → profile_screen.tscn
  ↳ Talentos   → talent_screen.tscn
  ↳ Chat       → world/town/chat_window/
  ↳ NPCs       → loja, banco, forja, encantamentos, trajes, tarefas, duelos...
  ↳ Portal     → cena da fase escolhida (world/stages/*.tscn)
```

### Autoloads relacionados à UI

| Autoload | Caminho | Uso na UI |
|----------|---------|-----------|
| `SaveManager` | `autoload/save_manager.gd` | Cópia local do progresso de cada personagem, até o próximo envio ao servidor, e o e-mail do "Lembrar-me". |
| `ClassManager` | `autoload/class_manager.gd` | Classe/vocação equipada atualmente. |
| `GameEvents` | `autoload/game_events.gd` | Sinais de experiência coletada, dano do jogador e upgrade de habilidade. |
| `GameSettings` | `autoload/game_settings.gd` | Volumes e modo de janela, guardados em `user://settings.cfg`; o botão Voltar do Android fecha a janela de cima. |
| `ScreenTransition` | `autoload/screen_transition.tscn` | Transições entre cenas/modais. |

### Paleta de cores (tema pixel)

- `INK` `#402630` — texto principal e bordas.
- `PEACH` `#F7C59F` — painéis de fundo e destaques.
- `TERRACOTTA` `#B06161` / `SELECTED` `#985D62` — botões normal/selecionado.
- `GOLD` `#F5C64E` — preços/recompensas.
- `GREEN` `#6FAE72` / `LIGHT_GREEN` `#9FE0A7` — vida e sucesso.
- `BLUE` `#70B9D2` — mana.
- `RED` `#B85354` — dano/derrota.

Botões, textos, painéis, abas e busca saem de `ui/scripts/pixel_ui.gd`, e os ícones pixel de `ui/scripts/pixel_icon.gd`. As peças maiores têm um arquivo cada em `ui/scripts/`:

| Peça | Para quê |
|---|---|
| `MenuBackground` | A pintura das ruínas atrás dos menus. |
| `ModalShell` | Janela inteira pronta: fundo, moldura, título, corpo e Voltar, dentro da área segura do celular. |
| `ModalBackdrop` | Fundo escuro; Esc ou Voltar do Android fecha só a janela de cima. |
| `ItemFilter` | A busca e as listas de tipo e classe das lojas, do catálogo e do mercado: `accepts(id)` e o sinal `changed`. |
| `ItemStats` | Os atributos de um item, dois por linha: `add(nome, valor, cor)`. |
| `PagedList` | Grade longa de itens (`ItemCard.tile`), uma página por vez: `fill(entries, build, empty_text, from_start)`. |
| `ItemSources` | Onde cada item é vendido ou cai: `ItemSources.text(id)`. |
| `TouchScroll` | Lista que rola com o dedo mesmo por cima dos botões. |
| `ListAndDetail` | Lista com o cartão do que foi escolhido: embaixo em pé, ao lado deitado. |
| `TapCard` | Cartão clicável por toque, mouse e teclado. |
| `Toasts` | Avisos curtos que somem: `Toasts.say(self, "texto", cor)`. |
| Tela de carregamento do site | `tools/web/shell.html`: a página do jogo na web, com a logo, a barra e o texto do que está carregando (`STEPS`). |
| `UpdateNotice` | Botão "Versão nova! Toque para atualizar", só na cidade e no login. A página do site descobre a versão (`tools/web/cache_bust.py`); o aplicativo de Android compara o número dele com o do último publicado. |
| `InstallButton` | Botão "Instalar no celular", só no login do site e só quando o celular aceita (`tools/web/shell.html`, `window.gameInstall`). O nome e os ícones da tela inicial ficam em `tools/app/web/`. |
| `TownDataToggle` | A setinha da cidade: recolhe os dados do topo e o chat, e guarda a escolha no aparelho (`GameSettings`). |
| `FeedbackWindow` | "Enviar feedback", no Menu da cidade e nas Opções: `FeedbackWindow.open(self)`. Vai para `home_feedback`. |
| `MenuWindow` | O Menu da cidade: mochila, personagem, talentos, opções, feedback, trocar personagem e, para GM, banimentos. Um item novo é uma linha em `_entries()`. |
| `BansWindow` | Banimentos por conta e por IP, na cidade, só para GM: `windows.bans.open_bans()`. |
| `ConfirmDialog` | Pergunta antes do que não tem volta (largar item, sair da guilda). |

### Balanceamento de magias

O `SpellData` (`abilities/base/spell_data.gd`) recebeu dois novos campos:

- `level_required` (int, padrão 1): nível mínimo da classe para desbloquear a magia.
- `unlocked_by_default` (bool, padrão true): se a magia está disponível desde o início.

**Todas as 4 vocações agora possuem magias de cura**, cada uma com valores diferentes:

| Magia | Vocação | Cura | Mana | Cooldown | Nível req. | Observação |
|-------|---------|------|------|----------|------------|------------|
| Exura Ico | Knight | 35 | 20 | 5.0 | 1 | Cura básica |
| Exura Med Ico | Knight | 70 | 70 | 10.0 | 5 | Cura média |
| Exura San | Paladin | 45 | 25 | 5.0 | 1 | Cura básica |
| Exura Gran San | Paladin | 85 | 60 | 10.0 | 8 | Cura forte |
| Exura Sio | Druid | 55 | 35 | 4.0 | 1 | Cura básica |
| Utura Sio | Druid | 30 | 25 | 12.0 | 1 | Cura leve |
| Exura Gran Mas Res | Druid | 45 | 100 | 12.0 | 8 | Cura de grupo |
| Exura Vita | Sorcerer | 60 | 40 | 6.0 | 1 | Cura do Sorcerer (NOVA) |

Outros ajustes de valores aplicados:

| Magia | Vocação | Dano | Mana | Cooldown | Nível req. | Observação |
|-------|---------|------|------|----------|------------|------------|
| Exori Gran | Knight | 58 | 55 | 4.0 | 8 | Dano/mana melhorado |
| Exevo Max Mort | Sorcerer | 95 | 90 | 7.0 | 8 | Dano aumentado, mana reduzida |
| Exeta Res | Knight | taunt | 50 | 8.0 | 8 | Área 160, provocação |
| Utito Tempo | Knight | buff | 60 | 20.0 | 8 | Dano +35%, vel +15% |

Outras magias mantêm `level_required = 1` e `unlocked_by_default = true`.

### Persistência de progressão

O `ExperienceManager` (`managers/experience_manager.gd`) agora carrega e salva o nível/XP por classe no `SaveManager`:

- Ao iniciar (`_ready` → `_load_progress`), restaura nível e XP da classe equipada (`ClassManager.current_class.id`).
- Ao ganhar XP (`increment_experience`) e ao subir de nível (`level_up`), persiste imediatamente via `SaveManager.set_class_stat` e `SaveManager.set_player_stat`.

Isso evita que o jogador perca a evolução ao reiniciar o jogo.

### Tela de Talentos / Habilidades

Nova cena `ui/scenes/talent_screen.tscn` (CanvasLayer, camada 2):

- **Árvore de talentos** dividida em 4 categorias: Combate, Magia, Sobrevivência, Utilidade.
- **Pontos de talento**: 1 ponto a cada 2 níveis (a partir do nível 3).
- Cada talento pode conceder bônus de atributo (vida, mana, defesa, velocidade, dano, etc.) ou desbloquear magias.
- O progresso é salvo por classe via `SaveManager.set_class_stat` / `get_class_stat`.
- Acessível pelo atalho **"Talentos"** no hub principal.
- O cartão do talento e a lista de magias ficam em `ui/scripts/talents/`.

Acessado pelo atalho **"Talentos"** no hub principal.

### Chat Global e de Guilda

As mensagens chegam por `NetworkManager` (sinal `chat_received`), que guarda as últimas 100 em `chat_log`; `chat_lines(canal)` devolve as de um canal.

A janela de chat é `world/town/chat_window/`, aberta pelo botão **Chat** da cidade, com as abas Global e Guilda.

### HUD unificado do jogo

Nova cena `ui/scenes/game_hud.tscn` (CanvasLayer) que reúne em uma única interface o jogo em tempo real:

- `ui/scripts/game_hud/hud_player_panel.gd`: retrato, vida, ataque, defesa, velocidade e magias da fase.
- `ui/scripts/game_hud/hud_stage_panel.gd`: relógio (vira "Chefe" na vez do chefão), ouro, abates e gemas.
- `ui/scripts/game_hud/hud_charge_bar.gd`: carga para escolher magia e o nível da partida (começa em 1 e sobe a cada escolha).
- `ui/scenes/game_hud.gd` desenha os corações; quem conta é `world/arena/stage_lives/stage_lives.gd` (queda, coração, volta com gemas).
- `ui/scripts/game_hud/hud_parts.gd`: peças comuns (painel, texto com contorno, ícone com número).
- Botão de pausa: emite `pause_requested`, e a fase abre o `pause_menu.tscn`.

O `main.gd` instancia o HUD automaticamente ao carregar a cena principal (`_setup_game_hud`). Se o `game_hud_scene` não for atribuído no Inspector, o jogo segue sem o HUD (sem quebrar o fluxo existente).

### Aplicativo de Android

`tools/app/build_android.sh` monta e assina o `Shadown.apk`; os ícones saem de
`python3 tools/app/build_icons.py`. O workflow `.github/workflows/aplicativo.yml`
olha de hora em hora a versão do site e, quando ela ainda não tem aplicativo,
publica um em Releases. Precisa dos segredos `ANDROID_KEYSTORE` e
`ANDROID_KEYSTORE_PASSWORD`. A chave e o nome do pacote (`br.com.shadown.jogo`)
nunca mudam: com outros, o Android trata como outro aplicativo e não atualiza.

## Equipamentos, cidade e modo online

- **Itens:** `items/data/items.json` traz 333 itens: os 319 da planilha do Fabio (espadas, machados, clavas, arcos, bestas, lanças, munição, varinhas, bastões, escudos, grimórios, capacetes, armaduras, calças, botas, amuletos, anéis, mochilas, relíquias e materiais), as 8 poções e ferramentas e as 6 chaves dos baús, com nível, vocação, raridade, atributos e durabilidade. A lista é gerada por `python3 tools/items/build_items_from_sheet.py` a partir de `data/items/item_sheet.json`; para criar um equipamento, acrescente uma linha na planilha. Os ícones (64x64) são recortados das folhas desenhadas para o jogo por `python3 tools/items/import_icon_sheets.py <pasta das folhas>`, que lê em `tools/items/icon_sheets.json` qual item está em cada lugar; as folhas ficam fora do repositório. 251 itens têm ícone animado: `tools/items/moves.json` diz como cada um se mexe (fogo que ondula, raio que pisca, magia que pulsa, metal que brilha) e `python3 tools/items/animate_icons.py` gera os `<id>_frames.png` e os tempos (`items/data/moving_icons.json`); rode de novo quando o ícone mudar. `ItemDatabase` lê o JSON.
- **Mochila e equipamento:** `PlayerInventory` (autoload) guarda bolsa, equipamento, munição, banco e recompensa diária. Itens de outra vocação ou de nível acima não podem ser equipados. Os atributos equipados entram na caçada (`player.gd` e as habilidades de espada e machado), e a vitória dá espólio.
- **Travar e desmanchar:** na mochila, um item travado (cadeado) não pode ser largado, desmanchado, vendido nem gasto. Desmanchar destrói o item e dá o pó dele (`dust` em `items.json`), que a forja gasta junto com o ouro (`FORGE_RULES.dust`).
- **Raridade:** é de cada peça, não do item. O item da lista é sempre o comum; ao cair, o servidor sorteia a raridade e quanto a mais de ataque, defesa ou armadura aquela peça tem (`QUALITY_RULES`, em `tibia-back-end/src/modules/inventory/item-quality.ts`, uma regra só para todos os monstros e baús). No jogo ela vem em `quality` (`{rarity, attack, defense}`; vazio = comum), na mochila, em `equipment_quality`, no mercado e no baú, e toda figura de item a recebe para mostrar a cor. O `rarity` de `items.json` só pesa no sorteio e no preço do conserto. Ao vender uma peça, mande o lugar dela na mochila (`index`).
- **Forja:** vai até +10, por item; no +10 a peça vestida pode subir de raridade, até lendário, sem perder o nível. Todos os números (preços, chances e bônus) ficam em `tibia-back-end/src/modules/forge/forge-rules.ts`, e o jogo os recebe em `GET /players/:id/forge`.
- **Encantamentos:** ficam em `tibia-back-end/src/modules/enchantments/enchantment-rules.ts`; para criar um, acrescente lá e ponha a figura em `ArtIcons`. `damagePercent`, `defense` e `maxHealth` valem em tudo; `stageBonus` só nas fases, com os nomes dos bônus dos talentos, e quem soma os dois é `StageBonuses`.
- **Banco:** o ouro guardado rende por dia (`BANK_RULES`, em `tibia-back-end/src/modules/bank/`). Não há tarefa noturna: os dias são pagos quando o personagem volta ao banco.
- **Baús:** a Banqueira Odete abre com as chaves que caem dos chefes. Conteúdo e chances ficam em `tibia-back-end/src/modules/chests/chest-rules.ts`, e o jogo os lê em `GET /chests`. A abertura (`world/town/chests_window/chest_opening.gd`) treme o baú fechado até o servidor responder e depois mostra o item subindo. Os desenhos saem de `python3 tools/ui_art/build_chest_frames.py`; baú novo é uma linha em `CHESTS`, lá.
- **Roleta:** também com a Banqueira Odete. O servidor sorteia, cobra e entrega (`tibia-back-end/src/modules/roulette/`); prêmios, preços e chances ficam em `roulette-rules.ts`, e `prize_wheel.gd` só gira até a resposta. Ao mexer num prêmio, o teste confere que a roleta continua custando mais do que devolve.
- **Detalhes de um item:** um toque abre, outro fecha. Numa lista, use `ItemInfo.toggle()` (`ui/scripts/item_info.gd`).
- **Linha de janela:** nunca texto solto. Use `IconCard` (`ui/scripts/icon_card.gd`): `for_item()` (item, com a cor da raridade), `for_player()` (personagem, com a posição ou o cargo) ou `for_art()` (figura de `ArtIcons`, `ui/scripts/art_icons.gd`). Depois `add_text()`, `add_bar()`, `add_price()` e `add_action()`. Opção nova de NPC ganha a figura em `PICTURES` de `npc_window.gd`.
- **Experiência:** `ExperienceBar` (`ui/scripts/experience_bar.gd`), no topo da cidade e no perfil.
- **Cidade:** `world/town/hub_world.tscn` abre depois da escolha do personagem. Tem Mercador, Ferreira, Maga (lojas com estoques diferentes), Banqueira, Mestra de missões (recompensa diária) e um portal. O mapa, as casas e os moradores são gerados por `python3 tools/world/build_hub_map.py <pasta com os desenhos>` (`world/town/data/hub_layout.json`).
  - **Mudar a cidade:** casas e objetos ficam em `PLACES`, caminhos em `ROADS`, moradores em `SPOTS` e `TOWNSPEOPLE`, no próprio script. Depois rode `npm run sync:town` em `tibia-back-end/`, porque o servidor confere as mesmas paredes. Casas e objetos são cenas `world/prefabs/props/town_*`; o arco do portal fica em `town_portal/portal_gate.gd`.
  - `hub_world.gd` só monta a cidade e mostra os avisos (`notice()`, `toast()`). O trabalho é de quatro peças: `desk` (`TownDesk`, abre janelas e segura o jogador), `talk` (`TownTalk`, quem está perto e o botão de conversar), `trips` (`TownTrips`, tudo que sai da cidade) e `news` (`TownNews`, o que o servidor avisa). As outras partes têm a própria pasta em `world/town/`: `town_map/` (chão, paredes e camadas), `town_npcs/` (moradores), `town_portal/` (portal), `idle_training/` (treino e caça offline), `town_hud/` (painel e outros jogadores), `npc_window/` (conversa) e uma `<nome>_window/` por janela.
  - **Janelas:** toda janela herda de `TownWindow` (`town_window.gd`) e tem uma linha em `TownWindows` (`town_windows.gd`). Abra com `windows`, por exemplo `town.windows.market.open_market("sell")`; de dentro de uma janela, `_hub.windows.guild.open_guild()`. O fundo e a moldura vêm de `_hub.desk.open_modal()`. Quem abre a partir da conversa fecha a conversa antes (`_close_then` em `npc_window.gd`).
  - `town_sprites.gd` tem a sombra, o nome sobre a cabeça e a cor de cada vocação, usados pelo jogador, pelos moradores e pelos outros jogadores.
  - O `TownHud` não consulta a cidade: emite sinais (`talk_pressed`, `idle_pressed`...) e recebe o que mostrar.
- **Ir para uma fase:** o Guarda Rui abre a janela das fases (`portal_window/`); a escolha chama `trips.choose_stage()`, que abre o portal (`TownPortal.open()`). O jogador sobe os degraus, some no redemoinho e só então o servidor recebe `enter_stage`. Se ele recusar, `turn_back()` devolve o jogador. O portal dorme enquanto nenhuma fase foi escolhida.
- **Treino e caça offline:** o jogador começa o treino no campo de treino, ou escolhe "Caçar offline" com o Guarda Rui e entra no portal. O personagem some da cidade para todos (`GameWorld.setAway` no servidor, `_show_away()` na cidade), e só o dono vê o `AwayPanel` com o tempo e os ganhos. Conta com o jogo fechado. Um personagem tem uma sessão por vez (`home_idle_training`), então nunca treina e caça junto, nem entra em fase. Ganhos por hora, limites (treino 12 horas, caça 8), mínimo de 10 minutos e a melhor raridade por nível da fase ficam em `IDLE_TRAINING_RULES` (`tibia-back-end/src/modules/idle-training/`). A caça offline paga experiência e ouro conforme o nível da fase e itens dos monstros dela, gasta um uso do equipamento e não conta para ranking, chefe nem tarefas. Teste: `tests/idle_training_test.gd`.
- **Fases do portal:** `world/stages/stage_registry.gd`. Uma fase com `scene` vazio aparece como "Em breve"; basta preencher o caminho da cena quando ela existir.
- **Online:** `NetworkManager` (autoload) conecta por WebSocket ao servidor do jogo (`tibia-back-end`, rota `/ws`) com o token do login. Todos jogam no mesmo mundo pela internet: o servidor guarda as posições, confere cada passo contra a velocidade, repassa o chat e mede o tempo das fases. Com conta e personagem, a cidade conecta sozinha; não existe modo solo: sem conexão a cidade mostra "Desconectado", tenta reconectar sozinha e não deixa entrar em fase. Se a conexão cair no meio de uma fase, o resultado vai pela API HTTP. Ouro, mochila e prêmios só vêm do servidor. Teste: `tests/online_only_test.gd`. Teste: `tests/network_test.gd` (dois jogos ao mesmo tempo, `-- a` e `-- b`, com o servidor de teste rodando).
- **Mensagem nova do servidor:** cada tipo (`"t"`) tem uma linha em `_handlers` e uma função `_on_...` em `autoload/network_manager.gd`. Quem lê e limita os campos é `ServerMessages` (`autoload/network/server_messages.gd`), que também guarda os textos de erro. Pedido que espera resposta usa `_ask()`. A conexão em si (abrir, cair, tentar de novo) é do `ServerLink` (`autoload/network/server_link.gd`).
- **Preço em botão:** `PixelUI.add_price_icon(botao, "gold")` ou `"gem"`. Saldo ou preço na tela: `PixelUI.make_pill()`.

## Animações e cidade com tiles do projeto

- `tools/sprites/build_character_frames.py` gera os SpriteFrames de 4 direções
  (idle, walk, attack, hitflash, death) em `entities/player/animations/` a partir das
  folhas 64x64 de `entities/player/sprites/`. Sorcerer usa `mage.png` e Druid `2.png`;
  Knight e Paladin vêm de `tools/sprites/build_puppet_mobs.py`; os NPCs da cidade
  ficam em `entities/npcs/animations/`.
- `tools/world/build_hub_map.py` monta a cidade com os desenhos do Fabio, em tamanho 1:1
  com os personagens. `tools/world/quilt.py` espalha uma textura sem repetição visível.
- O jogador toca `hitflash` ao levar dano, ajusta a velocidade da caminhada ao
  movimento e envia a animação atual para os outros jogadores online.

## Back-end e banco de dados (tibia-back-end)

A pasta `tibia-back-end/` tem a API em Node.js + TypeScript que liga o jogo ao
banco PostgreSQL do site. Ela segue o padrão de repositório: rotas chamam
serviços, serviços chamam interfaces de repositório, e só os repositórios
falam SQL. Detalhes, rotas e proteção dos dados estão em `tibia-back-end/README.md`.

No Godot, o autoload `ApiClient` (`autoload/api_client.gd`) cuida do endereço, da sessão e do
personagem ativo. Cada assunto do servidor tem o seu arquivo em `autoload/api/` (classe
`ApiPart`), com as chamadas e a última resposta: `ApiClient.forge.upgrade("faca")`,
`ApiClient.wallet.gold`. Assunto novo = arquivo novo ali e uma linha em `ApiClient`; se guarda algo
do personagem, entra também em `_of_character` e se limpa em `forget()`. O autoload
`NetworkManager` é igual para o mundo online: ele tem a conexão, e cada parte de
`autoload/network/` (`NetPart`) tem as suas mensagens em `handlers()`:
`NetworkManager.chat.send("oi")`. As chamadas principais:

- a tela de login usa `/auth/login` e o botão "Criar conta" usa `/auth/register`;
- ao escolher a vocação, o jogo busca ou cria o personagem da conta e carrega o
  save do servidor, montado das tabelas do personagem (nível, talentos, magias);
- cada `SaveManager.save()` também envia o save ao servidor, alguns segundos depois;
- a tela de fim de caçada registra a partida em `/players/:id/stages/:stageId/runs`.

O jogo é só online: se a API não responder, não dá para entrar em fase, comprar nem
vender. O save local guarda o progresso até o próximo envio. O endereço fica em
`project.godot` (`tibia/api/base_url`) ou em `user://api.cfg`.
Teste: `tests/api_client_test.gd` roda contra `tibia-back-end/tests/e2e/memory-server.ts`.

### Conteúdo do jogo vindo do banco (fase 2)

Itens e mercadores ficam nas tabelas `home_item`, `home_npc` e
`home_npcitemssells` do banco (migração `008_items_in_home_tables.sql`). A
tabela `home_content_version` guarda o número da versão do conteúdo; quem muda
um item aumenta esse número.

- A API entrega `GET /content/version` e `GET /content` (públicas, sem dados de jogador).
- O autoload `ContentService` usa a cópia salva em `user://content.json`, pergunta a
  versão ao servidor e baixa tudo só quando ela mudou. Depois avisa com
  `GameEvents.content_updated`.
- `ItemDatabase` lê o que o `ContentService` entrega. Sem servidor e sem cópia,
  usa `items/data/items.json`, que continua indo com o jogo.
- `durability` (coluna `max_durability`) é quantos usos um item novo tem (40); anéis,
  amuletos, mochilas, munição e consumíveis não têm. Cada caçada e cada invasão gasta 1
  uso do que está vestido e 1 do encantamento dele, em contas separadas. Quem conta é
  a API (`src/modules/wear`); o jogo mostra (`WearApi`, `RepairWindow`, `GearNews`).
- `tools/content/build_items_migration.py` gera a migração a partir do
  `items.json`; `migrations/undo/008_undo.sql` desfaz tudo à mão.

## Luta ao vivo entre jogadores (arena)

Dois personagens da mesma faixa de nível andam, atacam e usam magias ao vivo por
até 2 minutos. Entra-se desafiando alguém na cidade ("Lutar na arena") ou pelo
botão "Procurar adversário" da janela de duelos. Vale os mesmos pontos do
duelo automático, e quem perde não perde nada.

O servidor manda em tudo; o jogo só diz para onde anda e o que usa, e mostra a resposta.

| Onde | O que faz |
|---|---|
| `tibia-back-end/src/realtime/arena-rules.ts` | Todos os números: mapa, tempo, velocidade e as magias de cada vocação. Para equilibrar, mude só aqui: o jogo recebe tudo ao abrir a luta. |
| `arena-match.ts` | Uma luta: passos, tiros, dano, cura e fim. Não conhece a rede. |
| `arena-queue.ts` | A fila de quem procura adversário e quem luta com quem. |
| `arena-hall.ts` | As lutas abertas e a volta para a cidade. |
| `movement.ts` | A conferência de cada passo, a mesma da cidade. |
| `world/duel_arena/duel_arena.gd` | A cena: junta o jogador, o adversário, os efeitos e a tela. |
| `world/duel_arena/arena_spells.gd` | Ícone, efeito e som de cada magia, tirados de `abilities/spells/`. |
| `autoload/network/server_messages.gd` | Lê as mensagens `arena_*`; o `NetworkManager` as entrega por sinais. |

Uma luta em que alguém sai antes de começar, ou em que ninguém acerta ninguém, não conta.

## Chefões e moradores novos

Cada fase tem um chefão. Ele aparece quando o relógio da fase chega a zero
(`ArenaTimeManager.boss_time_started`); os monstros comuns param de nascer e a
fase só é vencida quando ele morre. Defesa, guarda e resistência tiram no máximo
metade de um golpe (`BossBase.MAX_BLOCKED_SHARE`), para nenhuma vocação ficar
sem conseguir matar o chefão.

| Fase | Chefão | Vida | Fases do chefão |
|---|---|---|---|
| Inferno de Lich | Behemoth Abissal | 2800 | garra, brasa, explosão de sangue, rugido do abismo |
| Floresta Sombria | Matriarca dos Espinhos | 2600 | espinhos, raízes, onda de espinheiros |
| Ruínas Antigas | Olho Coroado | 1800 | garra, pulso |
| Cavernas Geladas | Colosso Glacial (resiste a gelo) | 3600 | punho, queda da geleira, armadura de gelo, nevasca |
| Cripta Esquecida (nível 20) | Rei Ossário (resiste a morte) | 4800 | raio de alma, tempestade de ossos, proteção real, onda da sepultura |
| Pântano Venenoso (nível 35) | Hidra do Lodo (resiste a terra) | 5500 | cuspe, mordida tripla, poça tóxica, cabeças renascem, miasma |

O Behemoth Abissal tem desenho próprio, feito pelo Fabio
(`tools/sprites/build_behemoth_sheet.py` tira o fundo e monta a folha; a morte é
um efeito, porque não há desenho dela). Rei Durgan, Chefe Urzok, Golem de Minério,
Estátua Desperta, Matriarca dos Espinhos, Ancião do Bosque, Senhor da Tempestade, Titã de Fogo e Gelo, Rei Afogado, Rei Ossário, Colosso Glacial,
Gárgula do Campanário, Cavaleiro do Vitral e Arcebispo Profano têm desenho de todos os lados
(`tools/sprites/build_puppet_mobs.py`; os cinco últimos em `puppet_mobs/great_bosses.py`). A `game_key` de um chefe nunca muda, mesmo
quando o nome muda. Os outros usam cada um um monstro que já veio com o
projeto (orc e blood monster do pacote
Tiny RPG, slime, espírito elétrico, mago encapuzado e o
monstro coroado), desenhado maior (`sprite_scale`) e com a cor da fase
(`sprite_tint`). O monstro comum continua do tamanho dele. A tabela de qual
monstro cada chefão usa fica em `tools/sprites/build_boss_frames.py`.

O Cavaleiro e o Paladino têm desenho próprio (`entities/player/sprites/knight.png`
e `paladin.png`, de `tools/sprites/build_puppet_mobs.py`). Sorcerer `mage.png` e
Druid a curandeira `2.png` vieram com o projeto
(`tools/sprites/build_character_frames.py`). O guerreiro `warrior.png` é o morador
Aventureiro Téo e o arqueiro verde `busharcher.png` é o monstro Arqueiro do Mato.

`BossBase` desenha o chefão maior (`sprite_scale`), vira para o jogador, usa a
animação de ataque, mostra uma barra com nome e fase no alto da tela e deixa o
corpo tocando a animação de morte. A migração `002_open_crypt_and_swamp.sql`
abre a Cripta e o Pântano no servidor.

### Itens que caem nas fases

O servidor sorteia os itens ao entrar na fase, pelo nível **da fase** e não do
jogador (`LOOT_RULES` em `loot-odds.ts`), com os itens que estão no
banco. Monstros comuns soltam itens durante a caçada e o chefão solta os dele ao
morrer. Cada monstro e chefe tem a sua
lista em `home_monsterloot` (migração 030), e o nível da fase decide quais itens dela
podem cair. O sorteio já diz qual monstro solta cada item. Monstro novo precisa de uma
migração com a lista dele. O jogo só mostra o sorteio no chão (`world/arena/stage_loot/`,
`items/pickups/loot_drop/`); quem põe na mochila é o servidor, no fim da partida,
conforme as mortes contadas e se o chefão caiu.

Cada arma ou armadura que cai tem a raridade sorteada à parte; chefões e perigo dão mais sorte.
O perigo da fase também aumenta a chance dos itens mais raros da lista, e lendários podem cair
dos chefões a partir da fase 50 e dos monstros a partir da fase 100 (`LOOT_RULES`, em
`loot-odds.ts`). A janela de informações mostra as chances no perigo normal.

### Equilíbrio das caçadas e dos duelos

- **Monstro comum:** a vida e o golpe vêm do nível da fase (`world/stages/stage_balance.gd`).
  `enemy_roster.json` só diz qual monstro é mais forte que o vizinho. Fase nova não precisa de ajuste.
- **Elementos:** cada monstro só diz a natureza dele (`nature`, em `enemy_roster.json` ou na própria cena); o que
  ela ataca, resiste e teme fica em `EnemyNature` (`entities/enemies/components/enemy_nature.gd`). O chefe tem
  `resistances` próprias no `.tres` (negativo é fraqueza). As peças protegem por `protects`, somado em
  `PlayerInventory.resistances()` até 30% por elemento. O golpe básico tem o elemento da arma, ou da flecha no arco
  (`element`, em `PlayerInventory.weapon_element()`). Nos duelos vale um quarto da proteção (`protectionShare`, em `DUEL_RULES`).
  `tests/elements_test.gd` avisa se uma fase ou chefe novo favorecer demais uma vocação.
- **Habilidade:** cada "+1 habilidade" de uma peça dá 1% de dano nas fases (`DAMAGE_PER_SKILL`) e 1 de ataque nos duelos (`gear-effects.ts`).
- **Experiência da fase:** o servidor paga mais nas fases de nível maior (`stageShare`, em `run-experience.ts`), a mesma
  conta da caça offline. Os frascos da partida não mudam, porque também abrem as escolhas de magia.
- **Chefe:** números próprios em `entities/bosses/data/`. Procure uma luta de 20 a 45 segundos.
- **Perigo:** de 1 a 10 (`DANGER_RULES`, em `danger-rules.ts`). A fase mais forte é de nível 120; os
  níveis 6 a 10 são o desafio de quem passou dela. Abre com 8 vitórias na fase (`winsToOpen`).
- **Velocidade 2x:** `HuntSpeed` (`world/arena/hunt_speed/`) muda o `Engine.time_scale` só na fase e fora das pausas.
  Relógio de verdade numa tela da fase? Use `create_timer(..., true, false, true)`, que ignora essa velocidade.
- **Fúria:** `EnemyRage` (`entities/enemies/components/`) entra em todo `StageEnemy` e cresce com o tempo de vida dele.
- **Personagem:** a vida da vocação cresce 1% por nível (`VocationData.health_at`).
- **Arco e besta:** batem com o ataque da flecha, que cresce com a forja do arco
  (`PlayerInventory.totals` no jogo e `DuelService.statsOf` no servidor). Lança e estrela são de arremesso.
- **Armas do começo:** 16 delas não usam o ataque da planilha (`BALANCED`, em
  `tools/items/build_items_from_sheet.py`, e migração 042), para as quatro vocações baterem parecido.
- **Duelo e arena:** cada vocação passa por uma parte diferente da defesa (`DUEL_RULES.blocked`).

`tests/stage_balance_test.gd` e `tibia-back-end/tests/balance.test.ts` acusam quando um item ou
regra nova tira isso do lugar.

### Imagem e informações da fase no portal

Cada cartão do portal mostra a imagem da fase (`world/stages/previews/<id>.jpg`)
e o botão "Informações", que abre `world/town/stage_info_window/`: tempo até o
chefe, experiência, ouro, gemas, monstros, chefe e os itens que cada um solta.
Os ganhos e as chances vêm de `GET /stages/:stageId/info`, com as mesmas contas
do sorteio. Os monstros vêm de `StageCreatures`
(`entities/enemies/stage_creatures/`), que lê os mesmos arquivos do
`EnemyManager`. Uma fase tem de 5 a 6 tipos de monstro do mesmo tema (`tests/stage_info_test.gd` confere), e a
lista do perfil é a mesma de `home_locationmonster` no servidor. Ao criar uma fase ou mudar o mapa ou os monstros dela, rode
`tools/world/build_stage_previews.gd` para refazer a imagem.

### Chefe da invasão

Quando o último monstro da praça cai, abre um portal vermelho (`world/town/raid_portal/`).
Quem entra vai para a arena do chefe (`world/raid_arena/`), uma sala só, onde todos lutam
contra o mesmo chefe com a mesma vida. A invasão só é vencida quando ele morre. Quem cai
volta à cidade e pode entrar de novo enquanto o chefe estiver de pé.

| Onde | O que faz |
|---|---|
| `tibia-back-end/src/realtime/world-raid.ts` | A invasão: horário, monstros da praça e danos. Os números, os lugares e os prêmios ficam em `raid-rules.ts` (`RAID_RULES`). |
| `tibia-back-end/src/realtime/raid-arena.ts` | O chefe: mapa, vida (cresce com cada um que entra) e passos (`RAID_ARENA_RULES`). |
| `tibia-back-end/src/realtime/raid-hall.ts` | Liga os dois aos jogadores: portal, entrada, saída, avisos e pagamento. |
| `world/raid_arena/raid_arena.gd` | A cena. O chefe é o `RaidBoss` de `world/town/raid_boss/`, com o desenho, as fases e os ataques dele. |

Na praça e na arena, os golpes dos outros aparecem (`world/town/raid_blows/`): a cada passo o
servidor manda quem acertou quem (`raid_blows`), e o jogo desenha o ataque básico da vocação.

O ouro é de quem ajudou em qualquer parte; as gemas, só de quem feriu o chefe.

### Stamina

O servidor cobra 5 por fase (jogada ou offline), 10 para começar o treino offline e 10 para enfrentar o chefe
da invasão (uma vez por chefe). A barra cheia é 30 e volta 1 ponto a cada 10 minutos. Tudo
fica em `STAMINA_RULES` (`tibia-back-end/src/modules/stamina/`); o plano do VIP entra ali, em
`planOf`. No jogo, `StaminaApi` guarda a resposta e conta os pontos que voltam, e a
`StaminaPill` mostra na cidade. Os bonecos do campo de treino não gastam. GM não gasta.

Moradores novos na cidade: Caçador Davi (mostra o livro dos chefões),
Alquimista Nádia (vende poções, antídotos e pergaminhos), Viajante Caio,
Sacerdotisa Lúcia e Aventureiro Téo (contam histórias e dicas, uma por vez em "Contar mais").

Teste: `godot --headless --path . --script res://tests/boss_npc_test.gd`.
