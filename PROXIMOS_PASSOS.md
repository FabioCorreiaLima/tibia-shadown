# Próximos passos

Atualizado em 19/12/2026. Diz o que já foi feito do plano de refatoração, o que
falta e como continuar. Serve para o Fabio e para qualquer sessão do Claude que
pegar o projeto depois. Leia junto com `ARQUITETURA_PROJETO.md`,
`PLANO_ESCALABILIDADE.md` e `tibia-back-end/docs/ESQUEMA_BANCO.md`.

## 1. Tarefas do Fabio (só você pode fazer)

Em ordem de importância:

1. **Trocar a senha do banco no Neon.** O endereço antigo ficou num commit
   público (`43f35f1`). Depois atualize o `DATABASE_URL` no Render (serviço da
   API) e faça um deploy da API.
2. **Gerar deploy hooks novos no Render** (site e API). Os atuais apareceram
   numa conversa, então trate-os como vazados.
3. **Fazer o Render publicar o site sozinho.** Escolha uma das duas opções:
   - salvar o hook novo do site como segredo `RENDER_SITE_DEPLOY_HOOK` no
     GitHub (Settings > Secrets and variables > Actions);
   - ou ligar o Auto-Deploy da branch `web-build` no Render.

   Hoje o CI já exporta o jogo e atualiza a `web-build` depois de cada merge.
   Só falta o Render publicar.
4. **Ligar o Auto-Deploy da API no Render** (branch `main`). O `render.yaml` já
   pede isso.
5. **Testar no jogo:**
   - uma compra e uma venda no mercado, que agora é transacional;
   - a forja, um traje, um encantamento e uma compra na loja, porque o
     `ApiClient` foi dividido.

## 2. O que já foi feito (PRs #75 a #82)

| Fase do plano | Feito |
|---|---|
| 1. Mercado transacional | `MarketService` usa unidade de trabalho (`src/database/unit-of-work.ts`). Vender, comprar e retirar confirmam ou desfazem tudo junto, com nova tentativa em deadlock. 8 testes de falha e de concorrência em `tests/market-transactions.test.ts`. |
| 2. Cidade | `world/town/hub_world.gd` foi de 2240 para cerca de 1120 linhas. Cada janela tem o próprio arquivo em `world/town/<janela>/`: mercado, guilda, ranking, duelos, trajes, chat, banco, forja, bestiário e portal. |
| 2. Cliente da API | `autoload/api_client.gd` foi de 1089 para 673 linhas. São 14 arquivos por assunto em `autoload/api/`. O `ApiClient` guarda a sessão, os valores e os sinais, e repassa o resto com os mesmos nomes. |
| 2. Inimigos | `AnimatedEnemy` foi de 519 para 346 linhas. As regras de ataque de cada família ficam em `entities/enemies/components/enemy_attack_profile.gd`, com teste de equivalência. |
| 3. CI | O `package-lock.json` lista os binários de todas as plataformas: o CI usa só `npm ci`. O workflow `.github/workflows/site.yml` exporta e publica o site depois que os testes passam na `main`. |
| Correções no celular | O painel de cima da cidade cabe na tela. O joystick e o DASH somem com janelas abertas. As cartas de magia ficaram menores, com estrelas, vagas e sorteio, e sempre aparecem 3. |

## 3. Próximos passos técnicos

### 3.1 Jogador: um caminho só para movimento e vida — conferido

Conferido no código: o jogador já usa só o caminho novo (`PlayerBase` com
`InputComponent` e `MovementComponent`). `player.tscn` não tem mais
`VelocityComponent` nem `DashComponent`, e `tests/player_components_test.gd`
confere isso.

- `VelocityComponent` fica: só os inimigos o usam.
- `DashComponent` não existe mais; a consulta morta a ele em
  `enemy_combat_handler.gd` foi removida.
- `HealthComponent` não é legado: jogador e inimigos o usam, dentro do
  `EntityBase`.

Nada mais a unificar aqui.

### 3.2 Inimigos: alvo com provocação (Fase 2)

O `EnemyBase._find_target()` respeita alvo forçado (provocação), mas o
`AnimatedEnemy._target()` sempre persegue o jogador. Se a provocação deve valer
para os monstros importados, faça `_target()` usar `_find_target()`. Isso muda
o comportamento, então combine com o Fabio antes e teste com uma magia de
provocação.

### 3.3 Cidade: `hub_world.gd` dividido — feito

O `hub_world.gd` foi para cerca de 630 linhas: monta a cidade, liga os sinais e
repassa pedidos às partes (veja "Cidade" em `ARQUITETURA_PROJETO.md`).
`tests/town_hud_test.gd` cobre o painel, os timers, a ordem de desenho dos
outros jogadores e a tecla de conversar.

O que sobra são os repasses às janelas (`open_market`, `show_guild_view`...),
que os testes chamam pela cidade. Para tirá-los, os testes precisam chamar as
janelas direto.

### 3.4 Respostas tipadas da API (Fase 2, aos poucos)

As respostas ainda circulam como `Dictionary`. Comece pelas mais usadas, como a
mochila (`items_api.gd`) e a carteira (`wallet_api.gd`): crie classes pequenas
que leem e validam a resposta.

### 3.5 Outras operações compostas no servidor (Fase 1) — feito

Forja, encantamento, compra e venda com NPC e fundar guilda agora usam a mesma
unidade de trabalho do mercado: cobrar e aplicar são uma transação só. Se um
passo do meio falha, ouro, gemas, mochila e níveis voltam como estavam, sem
estorno manual. Os testes de falha no meio estão em
`tibia-back-end/tests/composite-operations.test.ts`.

Fica de fora, de propósito: coisas que só mexem em uma tabela, que já são
atômicas.

### 3.6 Mundo online (Fase 4, só quando houver muitos jogadores)

O `tick` de `tibia-back-end/src/realtime/game-world.ts` manda a lista completa
de jogadores para cada pessoa da cidade, 10 vezes por segundo. O custo cresce
com N². Antes de mudar:
1. Medir a duração do tick e o tamanho das mensagens.
2. Depois, mandar só quem mudou ou dividir a cidade em salas (veja
   `PLANO_ESCALABILIDADE.md`).

## 4. Como trabalhar no projeto

- **Testes do jogo:** `tools/ci/run_godot_tests.sh` (com a variável `GODOT`
  apontando para o Godot 4.7.1).
  - Para incluir o teste do cliente, suba a API em memória com
    `cd tibia-back-end && npx tsx tests/e2e/memory-server.ts 3456` e rode
    `tools/ci/run_godot_tests.sh http://127.0.0.1:3456`.
- **Testes da API:** em `tibia-back-end`, rode `npm ci --include=dev`,
  `npm run typecheck` e `npm test`.
- **Publicar o site:** basta fazer o merge na `main`. O workflow "Site" exporta
  e atualiza a `web-build`.
  - Para voltar a uma versão anterior: Actions > Site > Run workflow, com o
    commit desejado.
- **Banco:** antes de qualquer migração, crie uma branch de backup no Neon,
  mostre ao Fabio o que muda e espere o sim. Cada migração atualiza o
  `ESQUEMA_BANCO.md` e traz o seu desfazer em `migrations/undo/`.
- **Regras do `CLAUDE.md`:**
  - não mova nem renomeie arquivos existentes;
  - nunca grave senhas, endereços do banco ou hooks no repositório.
