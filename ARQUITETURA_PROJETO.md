# Arquitetura do projeto

## 1. Diagnóstico e estratégia de migração

Antes desta refatoração, o jogador era uma `CharacterBody2D` com movimento,
animações, seleção de classe e dano ligados diretamente a
`scenes/game_object/player/player.gd` e a componentes de cena (`HealthComponent`,
`VelocityComponent` e `DashComponent`). Os atributos vinham de `PlayerClass`,
mas ataques e efeitos ficavam nos controladores de habilidade e nas cenas de
efeito.

Os inimigos também tinham dois caminhos distintos: cenas próprias para mobs
antigos e `AnimatedEnemy`, que monta as animações e escolhe ataques por família.
`EnemyManager` lia variantes de `resources/elusion/enemy_roster.json`; os
registros marcados como boss ainda eram tratados por esse mesmo script, sem uma
classe ou dados específicos de boss. Os mapas já usavam `EnemyStageProfile`
para selecionar IDs desse roster.

A nova arquitetura foi adicionada em `src/` e `data/`, sem mover os caminhos
legados usados por cenas, autoloads, UI e recursos. `Player` agora deriva de
`PlayerBase`, e `AnimatedEnemy` de `EnemyBase`; a lógica antiga e seus
componentes continuam ativos para preservar o jogo. O seletor disponibiliza
Knight, Paladin, Sorcerer e Druid com recursos `VocationData`. O `EnemyManager`
também pode usar uma lista opcional de `EnemyData` e um `BossData`; com os novos
campos vazios, continua usando o fluxo anterior.

As magias listadas estão configuradas como dados e usam o efeito genérico
procedural. Dano, mana, cooldown, área e duração são valores iniciais para
ajuste no Inspector, não uma afirmação de balanceamento oficial do Tibia.
Knight e Paladin reutilizam a arte animada de Soldier disponível; Druid reutiliza
as animações direcionais do Mage. Não foram criados sprites novos nesta etapa.

## 2. Mapa de pastas

### Nova arquitetura

| Caminho | Conteúdo |
|---|---|
| `src/core/entity_base.gd` | Atributos, estado, dano, cura, mana, imunidades e feedback comum. |
| `src/abilities/spell_data.gd` | Resource editável com dados de magia. |
| `src/abilities/spell_caster_component.gd` | Cooldowns, custo de mana, seleção de alvo e instanciação de efeitos. |
| `src/abilities/spell_effect.gd` / `.tscn` | Efeito genérico para alvo, área, onda, projétil, cura e buffs. |
| `src/entities/player/player_base.gd` / `.tscn` | Jogador orientado por `VocationData`. |
| `src/entities/player/vocation_data.gd` | Tipo de Resource para vocações. |
| `src/entities/enemies/enemy_base.gd` / `.tscn` | IA genérica de perseguir/atacar, dados, dano e loot. |
| `src/entities/enemies/enemy_data.gd` | Tipo de Resource para mobs. |
| `src/entities/bosses/boss_base.gd` / `.tscn` | Boss com fases genéricas e sinais próprios. |
| `src/entities/bosses/boss_data.gd` | Dados de boss, derivados de `EnemyData`. |
| `src/entities/bosses/boss_phase_data.gd` | Limite de vida, atributos e magias de uma fase. |
| `data/vocations/` | Um `.tres` por vocação. |
| `data/spells/{knight,paladin,sorcerer,druid}/` | Recursos `.tres` de cada magia de vocação. |
| `data/spells/enemies/` | Exemplos de ataques reutilizáveis de inimigos e bosses. |
| `data/enemies/` | Exemplos de `EnemyData` prontos para o `EnemyBase`. |
| `data/bosses/` | `BossData` de exemplo e recursos de fases. |
| `tests/architecture_smoke_test.gd` | Verificação automatizada de dados, conjuração e fases. |

### Conteúdo legado mantido

| Caminho | Responsabilidade atual |
|---|---|
| `scenes/game_object/player/` | Cena de jogo do jogador, controles mobile, animações e integração com componentes antigos. |
| `scenes/game_object/enemies/` | `AnimatedEnemy`, projéteis e ataques importados. |
| `scenes/manager/enemy_manager.gd` | Spawn legado por `WeightedTable`, roster JSON e perfis de fase; também aceita os novos Resources. |
| `resources/player_classes/` | Configuração visual usada pela tela de seleção, agora ligada a `VocationData`. |
| `resources/elusion/frames/` | Animações reutilizadas pelos recursos e entidades. |
| `resources/stages/` | Perfis de mapas que continuam usando IDs do roster legado. |
| `scenes/auto_load/` | Autoloads registrados em `project.godot`, incluindo `ClassManager`. |
| `scenes/ui/` e `scripts/ui/` | UI e telas existentes, mantidas nos caminhos originais. |

## 3. Classes e fluxo de execução

### `EntityBase`

Herda de `CharacterBody2D`. Fornece vida/mana máximas e atuais, velocidade,
defesa, regeneração de mana, imunidades por elemento, estado básico, barra de
vida, feedback visual, `take_damage()`, `heal()`, `spend_mana()` e sinal
`entity_died`. Buffs temporários são aplicados por
`apply_spell_buff(dano, defesa, velocidade, duração)`.

### `PlayerBase` e `VocationData`

`PlayerBase` aplica atributos, animações e lista de magias de `VocationData`.
O `Player` existente herda dessa classe, preservando seus controles, dash,
componentes de vida e ataques já presentes. O `ClassManager` disponibiliza as
quatro vocações; suas entradas em `resources/player_classes/` apontam para os
Resources em `data/vocations/`.

O jogador legado continua usando seus controladores de ataque já existentes.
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
loot opcional. Para manter compatibilidade, quando o `EnemyBase` é herdado pelo
`AnimatedEnemy` sem `EnemyData`, o dano é encaminhado ao `HealthComponent`
legado.

### `BossBase`, `BossData` e fases

`BossBase` herda de `EnemyBase`. Escolhe fases conforme a fração de vida,
substitui a lista de magias e aplica multiplicadores de dano/velocidade. Emite
`phase_changed` e `boss_defeated`; o loot configurado é criado pelo fluxo comum
de morte de `EnemyBase`. Ordene as fases do maior para o menor
`minimum_health_fraction` (por exemplo: `1.0`, `0.65`, `0.3`).

## 4. Vocações e arquivos de magia

Os valores de dano/mana/cooldown podem ser alterados em cada Resource no
Inspector. Os caminhos abaixo são relativos a `res://`.

### Knight — `data/vocations/knight.tres`

- `exori` — `data/spells/knight/exori.tres`
- `exori gran` — `data/spells/knight/exori_gran.tres`
- `exori mas` — `data/spells/knight/exori_mas.tres`
- `exori ico` — `data/spells/knight/exori_ico.tres`
- `exura ico` — `data/spells/knight/exura_ico.tres`
- `exura med ico` — `data/spells/knight/exura_med_ico.tres`
- `exeta res` — `data/spells/knight/exeta_res.tres`
- `utito tempo` — `data/spells/knight/utito_tempo.tres`
- `utamo tempo` — `data/spells/knight/utamo_tempo.tres`

### Paladin — `data/vocations/paladin.tres`

- `exevo mas san` — `data/spells/paladin/exevo_mas_san.tres`
- `exori san` — `data/spells/paladin/exori_san.tres`
- `exori con` — `data/spells/paladin/exori_con.tres`
- `exura san` — `data/spells/paladin/exura_san.tres`
- `exura gran san` — `data/spells/paladin/exura_gran_san.tres`
- `utori con` — `data/spells/paladin/utori_con.tres`
- `utori hur` — `data/spells/paladin/utori_hur.tres`

### Sorcerer — `data/vocations/sorcerer.tres`

- `exevo vis hur` — `data/spells/sorcerer/exevo_vis_hur.tres`
- `exevo flam hur` — `data/spells/sorcerer/exevo_flam_hur.tres`
- `exevo max mort` — `data/spells/sorcerer/exevo_max_mort.tres`
- `exevo mort ora` — `data/spells/sorcerer/exevo_mort_ora.tres`
- `exevo gran mas vis` — `data/spells/sorcerer/exevo_gran_mas_vis.tres`
- `exevo gran mas flam` — `data/spells/sorcerer/exevo_gran_mas_flam.tres`
- `utamo vita` — `data/spells/sorcerer/utamo_vita.tres`
- `exori moe tempo` — `data/spells/sorcerer/exori_moe_tempo.tres`
- `exori kor tempo` — `data/spells/sorcerer/exori_kor_tempo.tres`

### Druid — `data/vocations/druid.tres`

- `exura sio` — `data/spells/druid/exura_sio.tres`
- `exura gran mas res` — `data/spells/druid/exura_gran_mas_res.tres`
- `exevo frigo hur` — `data/spells/druid/exevo_frigo_hur.tres`
- `exevo gran frigo hur` — `data/spells/druid/exevo_gran_frigo_hur.tres`
- `exevo tera hur` — `data/spells/druid/exevo_tera_hur.tres`
- `exevo gran mas frigo` — `data/spells/druid/exevo_gran_mas_frigo.tres`
- `exevo gran mas tera` — `data/spells/druid/exevo_gran_mas_tera.tres`
- `utito dru` — `data/spells/druid/utito_dru.tres`
- `utura sio` — `data/spells/druid/utura_sio.tres`

## 5. Criar conteúdo pelo Inspector

### Novo mob

1. Duplique `enemies/data/mobs/skeleton.tres` e salve em
   `enemies/data/mobs/`.
2. No Inspector, altere `enemy_id`, `display_name`, `sprite_frames`, vida,
   velocidade, alcance, defesa, recompensa e lista `spells`.
3. Na cena principal, selecione `EnemyManager` e adicione o novo Resource a
   `data_enemy_roster`. `data_enemy_scene` já aponta para
   `src/entities/enemies/enemy_base.tscn`.
4. Execute o jogo. Se `data_enemy_roster` estiver vazio, o spawn legado
   continua sendo usado.

### Novo boss

1. Duplique `data/bosses/crowned_beholder.tres` e configure o nome, animação,
   atributos, imunidades, ataques e loot.
2. Duplique/edite os Resources em `data/bosses/` para criar fases; ajuste o
   limite de vida e selecione as magias de cada fase.
3. Na cena principal, atribua o novo Resource à propriedade `data_boss` do
   `EnemyManager` e ajuste `data_boss_spawn_difficulty`. A cena padrão é
   `src/entities/bosses/boss_base.tscn`; o boss aparece uma vez ao atingir o
   nível de dificuldade configurado.

### Nova magia ou ajuste de uma magia

1. Duplique um `.tres` de `data/spells/` e atualize `spell_name`,
   `display_name`, custo, cooldown, dano/cura, tipo, elemento e área.
2. Mantenha `effect_scene` apontando para
   `src/abilities/spell_effect.tscn` para usar o efeito genérico, ou atribua uma
   cena própria com raiz `SpellEffect`.
3. Abra o `.tres` da vocação e adicione a nova magia à lista `spells`.
   `SpellCasterComponent` usa o Resource para validar e executar a conjuração.

## 6. Verificação

Execute o teste de arquitetura em modo headless:

```powershell
& "C:\caminho\para\Godot_v4.7.2-stable_win64.exe" --headless --scene "res://tests/architecture_smoke_test.tscn" --path "C:\caminho\para\o\projeto"
```

O teste verifica as quatro listas completas, cenas de efeito, dano de uma magia,
aplicação de `EnemyData` e transição de fase do boss.
