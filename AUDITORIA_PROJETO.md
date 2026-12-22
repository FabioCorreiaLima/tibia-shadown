# Auditorias Técnica — Tibia Shadown (Godot 4.7 + GDScript)

**Data:** 16/12/2026  
**Projeto:** Tibia Shadown  
**Local:** `/data/user/0/com.vscodroid/files/projects/tibia-shadown/`  
**Engine:** Godot 4.7 (Forward Plus)  
**Linguagem:** GDScript  
**Resolução:** 432×960 (portrait/mobile-first)

---

## 1. SKILLS ENCONTRADAS E DISPONÍVEIS

### Repositório 1 — `edemaistre/godot-expert-skills` (v0.1, 14 skills)

| Skill | Nome | Quando usar |
|-------|------|-------------|
| `godot-expert` | Lead skill — protocolo técnico, toolkit `gd_*`, channels | Qualquer tarefa Godot 4.7 |
| `godot-architecture` | Estrutura de pastas, Resources, components, autoloads, typing gate | Estruturar código do jogo |
| `godot-2d` | TileMapLayer, top-down controller, pixel art, Camera2D | Jogos 2D, top-down |
| `godot-3d-world` | CharacterBody3D, CSG, GridMap, Jolt, GLB import | Jogos 3D (não se aplica ao 2D) |
| `godot-rendering-lighting` | Renderer, GI, sombras, pós-processamento | Renderização 3D (não se aplica ao 2D) |
| `godot-shaders` | `.gdshader`, VisualShader substitutos | Shaders customizados |
| `godot-vfx` | GPUParticles2D, trails, impact, juice | Efeitos visuais |
| `godot-animation` | AnimationPlayer, AnimationTree, Tweens | Animações |
| `godot-ui` | Control layout, containers, Theme, HUD, menus, foco | UI do jogo |
| `godot-gameplay` | State machines, AI, hitbox/hurtbox, inventário, save/load | Sistemas de gameplay |
| `godot-audio` | Buses, efeitos, áudio espacial, música adaptativa | Áudio |
| `godot-multiplayer` | ENet, WebSocket, RPCs, MultiplayerSpawner, autoridade | Multiplayer online |
| `godot-pipeline-automation` | CLI, CI, editor plugins, GUT, gdUnit4 | Automação |
| `godot-performance-export` | Profiling, monitores, stutter, export mobile/web/desktop | Performance e export |

### Repositório 2 — `grndctrl/godot-skills` (1 skill)

| Skill | Nome | Quando usar |
|-------|------|-------------|
| `godot-project-organization` | Estrutura "Function First" — pastas por função, não por tipo de arquivo | Organizar pastas do projeto |

### Skill já instalada no projeto

```
/data/user/0/com.vscodroid/files/projects/tibia-shadown/.claude/skills/
└── godot-project-organization/     (já presente)
```

### Como o Cline utilizará as Skills

Cada `SKILL.md` é lida como contexto de sistema:

- **`godot-project-organization`**: Pasta por função, snake_case no disco/PascalCase em código, padrão "uma coisa = uma pasta", nunca move arquivos existentes sem pedido explícito.
- **`godot-architecture`**: Scenes que rodam sozinhas, dados em Resources, componentes pequenos, autoloads apenas de sinais, tipagem estática como gate.
- **`godot-2d`**: TileMapLayer, controle top-down, câmera, pixel art.
- **`godot-gameplay`**: State machines, hitbox/hurtbox, IA de inimigos, inventário.
- **`godot-ui`**: Layout de containers, Theme em código, foco, matriz de layouts.
- **`godot-multiplayer`**: Autoridade por objeto, RPCs como requisição, teste com latência.


## 2. ESTRUTURA ATUAL DO PROJETO

### Caminho do projeto

```
/data/user/0/com.vscodroid/files/projects/tibia-shadown/
```

### Configuração (`project.godot`)

| Configuração | Valor |
|--------------|-------|
| Engine | Godot 4.7 (Forward Plus) |
| Cena principal | `res://ui/scenes/LoginScreen.tscn` |
| Resolução | 432×960 (portrait/mobile-first) |
| Stretch mode | `canvas_items` |
| Stretch aspect | `expand` |
| Autoloads | 12 registrados |
| Camadas físicas | Terrain(1), Player(2), Enemy(3), EnemyCollision(4), Item(5), Shop(6) |
| API | `https://tibia-back-end.onrender.com` |

### Mapa de pastas (conforme `ARQUITETURA_PROJETO.md`)

| Pasta | Conteúdo |
|-------|----------|
| `entities/player/` | `base/`, `scenes/`, `stats/`, `vocations/`, `classes/`, `animations/`, `sprites/` |
| `entities/enemies/` | `base/`, `scenes/`, `data/`, `animations/`, `sprites/` |
| `entities/bosses/` | `base/`, `data/`, `data/phases/`, `animations/`, `sprites/`, `portraits/`, `boss_registry.gd` |
| `entities/npcs/` | `animations/`, `portraits/` |
| `items/` | `item_database.gd`, `data/items.json`, `weapons/`, `equipment/`, `consumables/`, `pickups/` |
| `abilities/` | `base/`, `spells/` (por classe), `scenes/`, `upgrades/`, `projectiles/`, `talents/` |
| `world/` | `town/`, `arena/`, `stages/`, `objects/`, `tiles/`, `prefabs/` |
| `ui/` | `scenes/`, `scripts/`, `art/`, `theme/` |
| `effects/` | `sprites/`, `scenes/`, `shaders/` |
| `audio/` | Músicas e sons |
| `core/` | `entity_base.gd`, `components/`, `camera/` |
| `managers/` | Inimigos, tempo, experiência, upgrades |
| `autoload/` | 12 autoloads registrados em `project.godot` |
| `data/` | Folhas de origem dos itens e a árvore de talentos |
| `tools/` | Scripts Python de geração de arte/dados |
| `tests/` | Testes automáticos |
| `third_party/` | Pacotes de arte |

## 3. PROBLEMAS IDENTIFICADOS (AUDITORIA)

### 🔴 Críticos — Arquitetura e Manutenibilidade

| # | Problema | Localização | Impacto |
|---|----------|-------------|---------|
| 1 | **Player.gd viola Single Responsibility** (199 linhas) | `entities/player/scenes/player.gd` | Acumula movimento, animação, combate, saúde, talentos, equipamento, arena. Difícil de testar e manter. |
| 2 | **Duplicação de sistemas de saúde** | `core/entity_base.gd` + `core/components/health_component.gd` | Ambos têm `current_health`, `take_damage()`, `heal()`. `Player.gd` faz fallback confuso entre os dois. |
| 3 | **Caminhos hardcoded de nós** | `player.gd`, `hub_world.gd` | `%PlayerTexture`, `$HealthComponent`, `$Abilities`, `$VelocityComponent`, `$DashComponent`, `$DamageIntervalTimer`. Qualquer mudança na cena quebra o script. |
| 4 | **Lógica de UI misturada com jogo** | `world/town/hub_world.gd` (399 linhas) | Constrói mapas, NPCs, portal, HUD, gerencia rede — deveria ser apenas o mundo da cidade. |
| 5 | **Sem máquina de estado (State Machine)** | `core/entity_base.gd` | Estados são enums simples (`EntityState`) sem transições controladas. |
| 6 | **Grupos de árvore como strings mágicas** | Vários scripts | `"player"`, `"enemy"`, `"boss"`, `"experience_manager"` espalhados como literais. |
| 7 | **`@onready` com caminhos frágeis** | `player.gd` | `@onready var player_texture: PlayerTexture = %PlayerTexture` — quebra se o nó for renomeado na cena. |

### 🟡 Médios — Tipagem e Performance

| # | Problema | Localização | Impacto |
|---|----------|-------------|---------|
| 8 | **Tipagem estática inconsistente** | Vários `.gd` | Alguns scripts usam tipos explícitos, outros usam `var` sem tipo ou `Dictionary` sem tipagem. |
| 9 | **`spell_caster` sem tipagem estrita em alguns pontos** | `abilities/base/spell_caster_component.gd` | `var caster: EntityBase` não inicializado, pode ser null. |
| 10 | **`_spell_sound` hardcoded** | `spell_caster_component.gd` | `preload("res://audio/switch1.ogg")` — caminho fixo, não configurável via Inspector. |
| 11 | **Dicionários não tipados para buffs** | `entity_base.gd` | `var _active_buffs: Dictionary = {}` — sem tipo para chaves/valores. |
| 12 | **Loop de cooldown itera sobre chaves mutáveis** | `spell_caster_component.gd` | `_process` modifica dicionário enquanto itera (funciona em GDScript mas é frágil). |

### 🟢 Baixos — Boas práticas

| # | Problema | Localização | Impacto |
|---|----------|-------------|---------|
| 13 | **`save_data` como Dictionary público** | `autoload/save_manager.gd` | `var save_data: Dictionary = {...}` exposto, pode ser modificado de fora. |
| 14 | **`PLAYER_CLASSES` com caminhos hardcoded** | `autoload/class_manager.gd` | Caminhos `res://entities/player/classes/knight.tres` etc. |
| 15 | **`NetworkManager` acessa `ApiClient` diretamente** | `autoload/network_manager.gd` | Acoplamento forte entre rede e API. |

| `tibia-back-end/` | API Node.js + TypeScript |
| `tibia_idle_ui/` | Protótipo idle separado |

### Hierarquia de classes

```
CharacterBody2D (Godot)
└── EntityBase (core/entity_base.gd)
    ├── PlayerBase (entities/player/base/player_base.gd)
    │   └── Player (entities/player/scenes/player.gd)  ← LEGADO
    ├── EnemyBase (entities/enemies/base/enemy_base.gd)
    │   └── BossBase (entities/bosses/base/boss_base.gd)
```


## 4. ANÁLISE POR SISTEMA

### 4.1 Player e Movimentação

**Cena:** `entities/player/scenes/player.tscn` + `player.gd` (extende `PlayerBase`)

**Movimento:**
- `PlayerBase._physics_process` usa `Input.get_vector` + `move_and_slide()`
- `Player._process` usa `VelocityComponent.accelerate_in_direction` + `move_and_slide()`
- **Problema:** Dupla lógica de movimento sobreposta.

**Animação:**
- `PlayerBase._play_movement_animation` + `Player.play_animation` — dois sistemas sobrepostos.

**Saúde:**
- `Player` usa `HealthComponent` (`$HealthComponent`)
- `PlayerBase` também tem `take_damage`/`heal`
- **Problema:** Conflito de responsabilidade entre `EntityBase`, `HealthComponent` e `Player`.

### 4.2 Classes e Atributos

**`VocationData`** (`entities/player/base/vocation_data.gd`):
- Resource com max_health, max_mana, movimento, defesa, spells
- Bem feito, segue o padrão de Resources

**`PlayerClass`**: Usado por `ClassManager` para seleção de classe. Liga vocação via `vocation_data`.

**4 vocações:** knight, paladin, sorcerer, druid — cada uma com `.tres` em `entities/player/vocations/`.

**Problema:** `ClassManager.current_class` é `PlayerClass` (preload), não há validação de nível para desbloquear classes.

### 4.3 Combate e Dano

**`EntityBase.take_damage()`**: Calcula dano mitigado por defesa, emite `health_changed`, aplica hit feedback.

**`HealthComponent.damage()`**: Simples clamp, emite sinais, tem `hold_death`/`downed` para revive.

**`Player.take_damage()`**: Fallback entre `super.take_damage()` e `legacy_health.call("damage", ...)`.

**`EnemyBase.take_damage()`**: Similar fallback.

**`BossBase.take_damage()`**: Chama `super.take_damage()` + atualiza barra + fase.

**Problema:** Três camadas de cálculo de dano sem unificação.

### 4.4 Habilidades e Magias

**`SpellData`** (`abilities/base/spell_data.gd`):
- Resource com mana_cost, cooldown, damage, heal, cast_type, element, effect_scene, etc.
- Excelente, bem estruturado

**`SpellCasterComponent`**: Valida cooldown/mana, instancia `SpellEffect`, gerencia áudio. Bem estruturado.

**`SpellEffect`**: Aplica dano/cura/buff conforme `cast_type` (TARGET, AREA, WAVE, PROJECTILE, BUFF, STANCE).

**`SpellVisuals`**: Estático, gerencia sprite sheets por magia. Cache de frames.

**Magias por vocação:** `abilities/spells/knight/`, `paladin/`, `sorcerer/`, `druid/`, `bosses/`, `enemies/` — cada uma com `.tres` + ícones + efeitos.

**Problema:** `SpellCasterComponent._spell_sound` hardcoded.

### 4.5 Inimigos e IA

**`EnemyBase`**: Persegue alvo no grupo `"player"`, ataca dentro de `attack_range`, usa `SpellCasterComponent`.

**IA simples:** Distância-based (idle → mover → atacar). Sem navegação (NavigationAgent2D).

**`_find_target()`**: Busca no grupo alvo, respeita `forced_target`.

**Problema:** Sem state machine para IA. Sem diferenciação de comportamentos (patrulhar, fugir, aggro).


### 4.6 Bosses

**`BossBase`** extende `EnemyBase`:
- Barra de vida na tela
- Fases (`BossPhaseData`)
- Troca de magias por fase
- `_face_target()`, `_leave_corpse()`

**`BossData`** extende `EnemyData`:
- Adiciona title, lore, stage_id, sprite_scale, portrait, phases

**Fases:** Ordenadas por `minimum_health_fraction` (1.0, 0.65, 0.3). Troca `spell_caster.configure()` na mudança de fase.

**5 chefões documentados:** Matriarca dos Espinhos, Olho Coroado, Colosso Glacial, Rei Ossário, Hidra do Lodo.

### 4.7 Inventário e Equipamentos

**`PlayerInventory`** (autoload):
- Bag (20 slots), equipment (slots), ammo, bank_gold, last_daily

**`ItemDatabase`**: Lê `items/data/items.json` (333 itens). Tem `has()`, `get_item()`, `max_stack()`, `is_usable()`, `random_loot()`.

**`combat_bonuses()`**: Converte equipamento em bônus de dano, defesa, vida, velocidade.

**Bom:** Separação clara entre dados (ItemDatabase) e estado (PlayerInventory).

**Problema:** `PlayerInventory` acessa `SaveManager` diretamente (acoplamento).

### 4.8 Itens e Drops

**`items/data/items.json`**: 333 itens com nível, vocação, raridade, atributos.

**`grant_hunt_loot()`**: Sorteia itens baseado em nível do jogador.

**Loot de inimigos:** `EnemyData.loot_scene` instanciado na morte.

**Geração:** `python3 tools/items/build_items_from_sheet.py`.

### 4.9 NPCs e Missões

**NPCs:** Construídos proceduralmente em `hub_world.gd` a partir de `hub_layout.json`. Sprites, name tags, shadows.

**Diálogo:** Uma linha por vez, opções por role (shop, bank, quests, bestiary, lore, talk).

**Missoes:** Tela `missions_screen.tscn` existe, mas não há sistema de missão visível nos scripts lidos.

**Bestiário:** `bestiary_screen.tscn` + dados de `BossRegistry.all()`.

### 4.10 Mapas

**`world/stages/`**: Uma cena por fase (dark_forest, ancient_ruins, ice_caverns, forgotten_crypt, poison_swamp, etc.).

**`StageRegistry`**: Lista estática de estágios com id, title, description, scene, level.

**`EnemyStageProfile`**: Perfis de inimigos por estágio.

**Cidade:** `world/town/hub_world.tscn` construído via código a partir de JSON.

**Tilesets:** `world/tiles/tileset.tres`, `terrain_tileset.tres`.

### 4.11 Interface e HUD

**Telas:** Login, CharacterSelect, MainHub, Profile, Missions, Shop, Inventory, Bestiary, End, Pause, Options, Talent, Chat, DualScreen, etc.

**`game_hud.tscn`**: HUD unificado (vida, mana, XP, timer, pausa).

**`pixel_ui.gd`**: Helpers (prepare_screen, make_panel, make_button, make_label).

**`pixel_icon.gd`**: Ícones pixel.

**`fantasy_skin.gd`**: Estilização de botões/paineis.

**Problema:** `hub_world.gd` constrói HUD da cidade manualmente (não usa cena separada).

### 4.12 Multiplayer e WebSocket

**`NetworkManager`** (autoload):
- WebSocket via `WebSocketPeer`, conecta em `wss://<api>/ws`
- Sinais: `status_changed`, `players_changed`, `chat_received`, `position_corrected`, `server_error`, `stage_recorded`, `gems_updated`
- `remote_players`: Dicionário id → {name, vocation, level, pos, anim, time}
- `send_state()`: Envia posição/animação a 10 Hz (`SEND_RATE`)
- `enter_stage()` / `leave_stage()`: Solicita ao servidor

**Problemas potenciais:**
- Não há predição de movimento client-side (rubber-banding possível)
- Não há interpolação de posições remotas além de `lerp` simples
- Não há autoridade explícita por objeto (cliente envia estado, servidor aceita)
- `WebSocketPeer` sem criptografia explícita além do WSS
- Não há reconexão automática robusta

### 4.13 Backend Node.js

Localizado em `tibia-back-end/`.
- API REST + WebSocket (`/ws`)
- Padrão de repositório: rotas → serviços → repositórios → SQL (PostgreSQL)
- Migrações SQL (`tibia-back-end/migrations/`)
- **Não modificado sem necessidade** (conforme regras)


## 5. ARQUIVOS QUE PRECISAM DE ATENÇÃO (PRIORIDADE)

### Alta prioridade (refatoração segura)

| Arquivo | Problema | Ação recomendada |
|---------|----------|------------------|
| `entities/player/scenes/player.gd` | 199 linhas, múltiplas responsabilidades | Extrair animação e input para componentes separados |
| `core/entity_base.gd` | Duplicação com HealthComponent | Unificar responsabilidade de saúde |
| `core/components/health_component.gd` | Sobreposição com EntityBase | Definir fonte única da verdade |
| `world/town/hub_world.gd` | 399 linhas, UI + jogo misturados | Extrair HUD para cena separada |
| `autoload/save_manager.gd` | Delegação confusa para DataPersistenceManager | Feito: um save só, por personagem |

### Média prioridade (organização)

| Arquivo | Problema | Ação recomendada |
|---------|----------|------------------|
| `abilities/base/spell_caster_component.gd` | Som hardcoded | Tornar configurável via Inspector |
| `autoload/class_manager.gd` | Caminhos hardcoded | Usar ResourceLoader dinâmico |
| `core/components/velocity_component.gd` | Usa `get_first_node_in_group('player')` | Injetar dependência via export |
| `world/arena/main.gd` | Referências diretas a Player e HealthComponent | Usar grupos e sinais |

### Baixa prioridade (documentação)

| Arquivo | Problema | Ação recomendada |
|---------|----------|------------------|
| `abilities/base/spell_visuals.gd` | Dicionário LOOKS hardcoded | Funciona, documentar expansão |
| `autoload/network_manager.gd` | Melhorias de multiplayer | Adicionar interpolação e predição |


## 6. MELHORIAS RECOMENDADAS (SEM ALTERAR MECÂNICAS)

| Área | Recomendação | Skill referência |
|------|-------------|------------------|
| **Arquitetura** | Criar `core/combat/damage_calculator.gd` para centralizar cálculo de dano | `godot-architecture` |
| **Player** | Extrair lógica de animação para componente separado; manter `player.gd` como orquestrador | `godot-architecture`, `godot-2d` |
| **Combate** | Unificar `EntityBase.take_damage()` e `HealthComponent.damage()` com delegação clara | `godot-architecture` |
| **Input** | Criar `core/input/input_handler.gd` para centralizar input (teclado, mobile, gamepad) | `godot-2d`, `godot-gameplay` |
| **Estado** | Criar `core/state/entity_state.gd` com state machine base | `godot-gameplay` |
| **Tipagem** | Adicionar tipos estáticos em todos os parâmetros e retornos | `godot-architecture` |
| **Nós** | Substituir `$Node` e `%Node` por `@onready` com `get_node_or_null` + validação | `godot-architecture` |
| **Grupos** | Criar constantes para grupos (`GROUP_PLAYER`, `GROUP_ENEMY`, etc.) | `godot-architecture` |
| **Multiplayer** | Adicionar interpolação de posições remotas e predição client-side | `godot-multiplayer` |
| **UI** | Extrair HUD da cidade para cena separada (`ui/scenes/town_hud.tscn`) | `godot-ui` |

## 7. PLANO DETALHADO DE EXECUÇÃO (10 ETAPAS)

| Etapa | Objetivo | Arquivos envolvidos | Risco |
|-------|----------|---------------------|-------|
| 1 | Auditoria completa | — | Zero (apenas leitura) |
| 2 | Organizar pastas e nomes | Nenhuma移动 de arquivos existentes | Zero |
| 3 | Player e personagens | `player.gd`, `player_base.gd`, `entity_base.gd` | Médio |
| 4 | Combate e habilidades | `core/combat/*` (novo), `spell_caster_component.gd`, `spell_effect.gd` | Médio |
| 5 | Inimigos e bosses | `enemy_base.gd`, `boss_base.gd` | Baixo |
| 6 | Inventário e equipamentos | `player_inventory.gd`, `item_database.gd` | Baixo |
| 7 | NPCs, missões e mapas | `hub_world.gd`, `stage_registry.gd` | Médio |
| 8 | Interface e HUD | `ui/scenes/*`, `ui/scripts/*` | Baixo |
| 9 | Multiplayer e WebSocket | `network_manager.gd` | Médio |
| 10 | Otimização e testes finais | Todos + `tests/` | Baixo |

**Regra de segurança:** Nenhuma etapa será executada sem autorização explícita para cada arquivo específico.

## 8. REGRAS DE SEGURANÇA

1. Não excluir arquivos sem autorização.
2. Não alterar mecânicas existentes sem autorização.
3. Preservar cenas, animações e spritesheets.
4. Preservar caminhos e referências.
5. Não quebrar o multiplayer.
6. Não modificar o backend sem necessidade.
7. Não substituir sistemas funcionais apenas por preferência arquitetural.


## 9. STATUS ATUAL

✅ **Auditoria concluída** — Este documento registra todos os problemas identificados sem modificar nenhum arquivo.

⏳ **Aguardando autorização** para iniciar a Etapa 2 (organização) e seguintes.

## 10. PRÓXIMO PASSO

Diga quais arquivos ou sistemas você autoriza eu começar a refatorar, e apresentarei o plano detalhado para cada um antes de tocar em qualquer código.
