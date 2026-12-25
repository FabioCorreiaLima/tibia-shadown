# Guia para a IA neste projeto

Sombraval: jogo em Godot 4.7, escrito em GDScript, inspirado no Tibia. A API e o servidor online ficam em `tibia-back-end/` (Node + TypeScript).

## Primeiro leia

- `docs/README.md`: índice de toda a documentação (como jogar, sistemas, combate, listas do jogo e publicação). Mudou um número que está em `docs/SISTEMAS.md` ou `docs/COMBATE.md`? Atualize a página no mesmo PR. Mudou item, fase, monstro, chefe, magia ou talento? Rode `tools/docs/build_catalog.gd`.
- `ARQUITETURA_PROJETO.md`: mapa de pastas (seção 2), classes base (`EntityBase`, `PlayerBase`, `EnemyBase`, `BossBase`, `SpellData`) e como criar vocações, monstros, chefões e magias. Siga o que está lá antes de qualquer outra regra.
- `tibia-back-end/docs/ESQUEMA_BANCO.md`: todas as tabelas do banco, colunas, chaves e ligações, e qual parte da API usa cada uma. Consulte antes de mexer no banco ou na API, em vez de procurar no banco.

## Skills de Godot

- `.claude/skills/godot-project-organization/`: onde colocar cada cena, script, recurso ou imagem nova e como nomear (snake_case no disco, PascalCase em `class_name` e nós). Veio de github.com/grndctrl/godot-skills, licença MIT (veja `ORIGEM.md` e `LICENSE` na pasta).

### Como a skill se encaixa nas pastas deste projeto

O layout padrão da skill (entities/, stages/, ui/, common/, utilities/...) não é o deste projeto. Não crie essas pastas novas. Use esta tabela:

| A skill diria | Neste projeto use |
|---|---|
| `entities/` (jogador, monstros, chefões, NPCs) | `entities/player/`, `entities/enemies/`, `entities/bosses/`, `entities/npcs/` |
| `entities/items/` | `items/` (dados em `items/data/items.json`) |
| magias e habilidades | `abilities/` |
| `stages/` e tilesets | `world/stages/`, `world/tiles/`, `world/town/` |
| `ui/` | `ui/` |
| `common/` (código genérico, sem depender do jogo) | `core/` |
| `utilities/` (autoloads e gerentes do jogo) | `autoload/` (registrados em `project.godot`) e `managers/` |
| `assets/` (música e fontes do jogo todo) | `audio/` e `ui/art/` |
| efeitos visuais | `effects/` |

Regras que valem sempre:

- Não mova nem renomeie arquivos existentes e não rode `scripts/audit_project.py` sem o Fabio pedir.
- Dentro das pastas acima, use o padrão da skill: uma coisa nova = uma pasta com cena e script do mesmo nome; dados em `Resource` (`.tres`) separados da cena.
- Dados do jogo no banco ficam nas tabelas `home_*` do site: pode acrescentar colunas anuláveis e linhas novas (como as migrações 008 e 009), mas nunca mude nem apague colunas ou linhas que o site já tem. Tabela que o site não tem (talentos) nasce como `home_*` também. Toda migração de conteúdo traz o seu desfazer em `tibia-back-end/migrations/undo/`.
- Toda migração nova em `tibia-back-end/migrations/` atualiza `tibia-back-end/docs/ESQUEMA_BANCO.md` no mesmo PR.
- Antes de mudar o banco: backup (branch no Neon), mostrar ao Fabio o que muda e esperar o sim.
- Nunca grave senha, endereço do banco ou chave de API em arquivos do repositório. O `.env` fica fora do git.

## Skills que não foram copiadas

As 14 skills de github.com/edemaistre/godot-expert-skills (godot-expert, godot-2d, godot-ui, godot-gameplay e outras) não estão no repositório porque aquele projeto não tem licença publicada. Para usar, instale na sua máquina seguindo o README de lá, ou peça ao autor que publique uma licença.
