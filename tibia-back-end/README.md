# tibia-back-end

API em Node.js + TypeScript que liga o Sombraval ao banco PostgreSQL (Neon)
que o site já usa, e servidor do mundo online, no mesmo processo. Ela lê as tabelas do site (`home_*`), acrescenta a elas só colunas
anuláveis e linhas novas do jogo (itens, vocações, magias, talentos), e cria as tabelas de que o jogo precisa (fases e partidas).

## Como rodar

```bash
cd tibia-back-end
npm install
cp .env.example .env      # coloque aqui a sua DATABASE_URL e um JWT_SECRET
npm run migrate           # aplica as migrações no banco do .env (só tabelas novas)
npm run dev               # API em http://localhost:3333
npm run typecheck         # tipos do código e dos testes
npm test                  # testes, sem precisar de banco
```

O `.env` fica fora do Git (veja `.gitignore`). Nunca coloque a senha do banco
no código, em commits ou em mensagens.

No jogo, o endereço da API fica em `project.godot` (`tibia/api/base_url`) ou em
`user://api.cfg`:

```ini
[api]
base_url="https://sua-api.exemplo.com"
```

O jogo vem apontando para `https://tibia-back-end.onrender.com`. Se o Render
der outro endereço, troque essa linha.

O jogo só funciona pelo servidor: a conta, os personagens e o save ficam no
banco remoto. Sem conexão, a tela de entrada avisa e não deixa jogar.

## Arquitetura

```
src/
  config/env.ts            variáveis de ambiente validadas com zod
  database/                pool do pg, transações (UnitOfWork) e migrações
  shared/                  erros, autenticação, paginação, campos comuns, cache, hash de senha do Django
  modules/<módulo>/
    *.repository.ts        contrato (interface) e tipos do módulo
    *.pg-repository.ts     implementação com SQL parametrizado
    *.memory-repository.ts implementação em memória para os testes
    *.service.ts           regras do jogo, sem HTTP e sem SQL
    *-rules.ts             números e contas, sem banco (o que se mexe para equilibrar)
    *.routes.ts            rotas Fastify e validação da entrada
  repositories.ts          a lista de repositórios e os de PostgreSQL
  container.ts             único lugar que liga os serviços entre si, no servidor e nos testes
  app.ts                   monta o app (plugins e segurança)
  routes.ts                liga cada módulo às suas rotas
  server.ts                sobe o servidor
  realtime/                mundo online: protocolo, regras, GameWorld (com StagePortal, TownChat, RaidHall, DuelLobby e ArenaHall), WorldSocket (uma conexão) e a rota /ws
migrations/                SQL das tabelas novas, aplicado por `npm run migrate`
tests/                     testes com vitest e um servidor em memória para o Godot
```

As camadas só conversam para baixo: rota → serviço → repositório. Os serviços
recebem os repositórios pelo construtor. `createServices` monta tudo a partir de
`Repositories`: o servidor passa os de PostgreSQL (`pgRepositories`) e os testes
os de memória (`tests/helpers.ts`), então os testes usam a mesma montagem do
servidor de verdade.

Serviço novo: crie o módulo, ponha o repositório em `repositories.ts`, o serviço
em `container.ts`, as rotas em `routes.ts` e a versão em memória em `tests/helpers.ts`.

### Mudanças que mexem em várias coisas de uma vez

Quando uma ação move mais de uma coisa (vender, forjar, encantar, terminar uma
fase, fundar uma guilda), o serviço roda todos os passos dentro de
`uow.run(async () => ...)`: ou tudo confirma ou tudo volta. Os repositórios não
recebem nada a mais: dentro de `uow.run`, toda consulta feita pela classe
`Database` (`database/pool.ts`) vai sozinha para a conexão da transação, e um
`run` dentro de outro entra no de fora.

Ao escrever um passo novo:

- Não use `Promise.all` com consultas dentro de `uow.run`: é uma conexão só.
- Avisar o mundo online (nível, guilda) é com `uow.afterwards(...)`: só acontece
  se a mudança foi gravada.
- Um erro engolido dentro da transação já a perdeu. O que nunca pode desfazer o
  resto (tarefa do dia, chefe do dia) roda depois, na sua própria transação.
- A ordem das travas é sempre personagem, depois conta ou mochila; outra ordem
  faz duas mudanças esperarem uma pela outra.
- Cada passo trava o personagem com `db.lockPlayer`; só o primeiro da transação
  vai ao banco, então repetir não custa nada. Se também vai ler o personagem, use
  `players.lockOwned`, que faz os dois de uma vez.
- Trave o que vai contar ou somar antes de ler (`players.lock`,
  `players.lockAccount`, `guilds.lock`). As carteiras dos dois lados de uma
  venda são travadas na ordem do id. Se o Postgres ainda desfizer uma transação
  por espera mútua, o `PgUnitOfWork` tenta de novo (até 3 vezes).
- Nos testes, `MemoryUnitOfWork` roda uma mudança por vez e, se algo falhar,
  volta os repositórios em memória como estavam (`snapshot()` em cada um).

### O que chega de fora

Tudo o que vem do jogo é conferido antes de chegar aos serviços:

- As regras de cada campo (chave do jogo, id, quantidade, perigo, texto) ficam
  em `shared/http/fields.ts`, uma vez só, para as rotas e para o mundo online.
- O corpo de uma rota é sempre `z.strictObject`: um campo desconhecido é
  recusado com 400. Por isso um campo novo vai primeiro para o servidor e só
  depois para o jogo.
- O personagem da rota vem de `ownCharacter`; outro id ou chave do endereço, de
  `idInAddress` e `keyInAddress`.
- Texto que outros jogadores leem passa por `shared/text.ts`, que tira os
  caracteres invisíveis.
- Um pedido tem até 16 KB; só o save (`PUT /players/:id/state`) vai até 256 KB.

`tests/hostile-inputs.ts` lista todas as rotas que mudam algo e manda valores
errados em cada campo. Rota nova que não entrar na lista faz o teste falhar.

### Testes com um banco de verdade

`tests/pg/` monta a base do site a partir de `docs/ESQUEMA_BANCO.md`, aplica
todas as migrações e usa a API com vários pedidos ao mesmo tempo. Se o documento
deixar de bater com o código, esse teste falha. Precisa de um Postgres onde dê
para criar bancos (nunca o de produção); sem a variável ele é pulado, e no
GitHub roda sempre:

```bash
TEST_DATABASE_URL=postgres://postgres:postgres@localhost:5432/postgres npm test
```

## Rotas

| Método | Rota | Login | O que faz |
|---|---|---|---|
| GET | /health | não | o servidor está de pé, e em qual versão (`commit`); não usa o banco, porque a hospedagem pergunta o tempo todo |
| GET | /health/database | não | o banco responde? 503 quando não |
| POST | /auth/register | não | cria login (`home_customuser`), conta (`home_account`) e, com `character`, o primeiro personagem, tudo de uma vez |
| POST | /auth/login | não | entra e devolve o token |
| POST | /auth/forgot-password | não | manda por e-mail um código de 6 números (responde 202 sempre, exista a conta ou não) |
| POST | /auth/reset-password | não | troca a senha com o código (`email`, `code`, `password`) |
| POST | /auth/remember | sim | "Continuar conectado": devolve o código deste aparelho, só até 5 minutos depois do login |
| POST | /auth/resume | não | troca o código do aparelho por um login novo (`token`) |
| POST | /auth/forget | não | esquece o aparelho (`token`), ao sair da conta |
| GET | /auth/me | sim | dados da sessão |
| GET | /gm/bans | sim, GM | contas banidas, até quando e por quê (sem o IP) |
| POST | /gm/bans | sim, GM | bane a conta de um personagem (`character`, `days`, `reason`) e, com `closeAddress`, o IP dela |
| DELETE | /gm/bans/:userId | sim, GM | libera a conta e o IP |
| GET | /players | sim | personagens da conta, o máximo que ela pode ter (`limit`) e o nível que abre cada coisa (`unlocks`) |
| POST | /players | sim | cria personagem com bolsa e equipamento vazios |
| GET | /players/:id | sim | um personagem |
| GET | /players/:id/town | sim | tudo o que a cidade mostra ao entrar, numa resposta só; cada parte é igual à da rota dela |
| GET | /players/:id/roulette | sim | roletas, prêmios com chances e giros que restam hoje |
| POST | /players/:id/roulette/spin | sim | paga um giro (`wheel`) e recebe o prêmio sorteado |
| GET | /players/:id/bestiary | sim | abates de cada monstro, os prêmios de cada passo e os que já pegou |
| POST | /players/:id/bestiary/:monster/claim | sim | recebe todos os prêmios desse monstro que estão esperando |
| GET | /players/:id/skills | sim | pontos de treino e o que ataque e defesa já dão, com o preço do próximo passo |
| POST | /players/:id/skills/train | sim | gasta pontos no próximo passo de `skill` (`attack` ou `defense`) |
| GET | /players/:id/quests | sim | os capítulos da história, quantos já fez e o progresso do atual |
| POST | /players/:id/quests/:quest/claim | sim | recebe o prêmio do capítulo atual e abre o próximo |
| GET | /players/:id/loot-filter | sim | itens que este personagem vende na hora em vez de carregar |
| POST | /players/:id/loot-filter | sim | põe (`ignored: true`) ou tira um `item` dessa lista |
| GET | /players/:id/friends | sim | amigos e pedidos, quem está online e quantos recados esperam |
| POST | /players/:id/friends | sim | pede amizade a `name`; se ele já tinha pedido, viram amigos |
| POST | /players/:id/friends/:friendId/accept | sim | aceita o pedido |
| DELETE | /players/:id/friends/:friendId | sim | desfaz a amizade, recusa ou retira o pedido |
| GET | /players/:id/friends/:friendId/messages | sim | os últimos recados com um amigo; ler marca como lido |
| POST | /players/:id/friends/:friendId/messages | sim | manda um recado (`text`), só para amigos |
| GET | /updates | não | novidades do jogo, a mais nova primeiro |
| GET | /players/:id/vip | sim | se a conta é VIP, até quando, o que ele dá e os planos |
| POST | /players/:id/vip | sim | compra um plano (`plan`) com gemas; os dias se somam |
| GET | /players/:id/gem-shop | sim | pacotes de gemas em reais, se a loja está aberta e o Pix que ainda espera |
| POST | /players/:id/gem-shop | sim | abre um pedido (`pack`) e devolve o QR code e o código Pix |
| GET | /players/:id/gem-shop/:orderId | sim | como está o pedido; pergunta ao Mercado Pago enquanto ele espera |
| POST | /payments/mercado-pago | assinatura | aviso do Mercado Pago de que um pagamento mudou |
| GET | /players/:id/gem-offers | sim | gemas à venda por ouro (as mais baratas primeiro), as próprias ofertas e as regras |
| POST | /players/:id/gem-offers | sim | põe gemas à venda (`gems`, `gold` pelo total) |
| POST | /players/:id/gem-offers/:offerId/buy | sim | compra uma oferta inteira |
| POST | /players/:id/gem-offers/:offerId/cancel | sim | retira a própria oferta; as gemas voltam |
| PATCH | /players/:id/progress | sim | salva vida, mana e lugar; o resto é do servidor: valor maior é recusado (422) e valor menor é ignorado |
| GET/PUT | /players/:id/state | sim | o save, montado das tabelas do personagem; o PUT só grava os talentos (`home_player_talent`) |
| GET | /players/:id/stages | sim | progresso nas fases |
| GET | /stages/drops | não | o que cada monstro e chefe solta em cada fase, para o catálogo de itens |
| GET | /stages/:stageId/info | não | tempo, ganhos e itens possíveis da fase, com a chance de cada um |
| POST | /players/:id/stages/:stageId/start | sim | começa uma partida e devolve o `runId`; o servidor marca a hora. Dentro da mesma fase no mundo online, devolve a partida que já está aberta |
| POST | /players/:id/stages/:stageId/runs | sim | encerra a partida com `{runId, cleared, kills}` e, para o bestiário, `monsters` (quantos caíram de cada um); tempo, pontos e itens (`loot`, `lootLost`, `items`) vêm do servidor |
| GET | /stages | não | fases |
| GET | /vocations | não | vocações |
| GET | /content/version | não | número da versão do conteúdo do jogo (`home_content_version`) |
| GET | /content | não | itens, mercadores, vocações (com a lista de magias), magias e talentos no formato que o jogo lê; o jogo baixa só quando a versão muda |
| GET | /servers | não | mundos do jogo |
| GET | /market | não | ofertas do mercado; `search`, `type` (tipo do item) e `vocation` (o que a vocação usa) filtram |
| GET | /online | não | quantos jogadores estão no mundo agora |
| WebSocket | /ws | sim, na 1ª mensagem | mundo online em tempo real |

Rotas com login esperam o cabeçalho `Authorization: Bearer <token>`.

## Cadastro

A tela "Comece sua jornada" do jogo manda tudo num pedido só:

```json
POST /auth/register
{
  "email": "jogador@exemplo.com",
  "password": "senha123",
  "character": { "name": "Sir Fabio", "vocation": "Paladin", "serverId": 1 }
}
```

`vocation` pode ser o nome ou `vocationId`; `serverId` é opcional e vem de
`GET /servers`. Se o nome do personagem já existir (409) ou a vocação não
existir (404), nada é gravado: nem a conta nem o personagem.

## Esqueci a senha

1. O jogo manda `POST /auth/forgot-password` com o e-mail.
2. Se o e-mail tiver conta, o servidor grava um código de 6 números em
   `home_customuser` (só o hash, nunca o código) e manda o código por e-mail.
   O código vale 30 minutos, aceita 5 tentativas e um código novo cancela o
   anterior. A resposta não espera o e-mail sair.
3. O jogo manda `POST /auth/reset-password` com e-mail, código e senha nova.
   A senha nova vai para `home_customuser` no mesmo formato do site (Django),
   e todos os logins antigos da conta terminam, inclusive no mundo online.

O envio usa o [Resend](https://resend.com). No servidor, defina
`RESEND_API_KEY` e `MAIL_FROM` (um remetente de um domínio verificado no
Resend, por exemplo `Sombraval <nao-responda@seudominio.com>`). Sem essas
duas variáveis, em produção a rota responde 503 e o jogo avisa que a
recuperação ainda não está ligada; em desenvolvimento o código aparece no
console do servidor.

## Venda de gemas por Pix

1. O jogador escolhe um pacote (`gem-shop-rules.ts`). O servidor grava o pedido em
   `home_transaction`, cria a cobrança no Mercado Pago (API de Orders) e devolve o
   QR code e o "copia e cola", que valem 30 minutos.
2. O Mercado Pago avisa em `POST /payments/mercado-pago`. O aviso só vale com a
   assinatura certa e, mesmo assim, o servidor pergunta ao Mercado Pago se foi pago.
   A janela do jogo também pergunta a cada 5 segundos, então as gemas entram mesmo
   que o aviso se perca.
3. As gemas entram uma única vez por pedido (`home_gemledger`, motivo `purchase`).
   Se o dinheiro for devolvido, saem as gemas que ainda restarem.

Para ligar:

1. No Mercado Pago, cadastre uma chave Pix na conta que vai receber.
2. Em [Suas integrações](https://www.mercadopago.com.br/developers/panel/app), crie
   uma aplicação e copie o **Access Token de produção**.
3. Em **Webhooks**, modo produção, cadastre
   `https://<seu-servidor>/payments/mercado-pago` com o evento **Order** e copie a
   **assinatura secreta**.
4. No Render, em Environment do servidor, crie `MERCADO_PAGO_ACCESS_TOKEN` e
   `MERCADO_PAGO_WEBHOOK_SECRET` com esses valores. Sem o primeiro a loja aparece
   fechada; sem o segundo os avisos são recusados e só a janela do jogo confirma.
5. Compre o pacote menor para conferir.

O e-mail da conta vai para o Mercado Pago, que exige o do pagador. A versão da Play
Store não pode usar esta loja: lá a venda é pelo faturamento do Google Play.

## Conta de GM (testes)

Uma conta com `home_account.account_type = 4` é de GM (o normal é 1). Para marcar ou
desmarcar outra conta, mude esse número; vale no próximo login, sem reiniciar o servidor.

Os personagens dessa conta jogam no nível máximo (400), com todas as fases e níveis de perigo
abertos, não perdem vida e batem 10 vezes mais forte. Esse nível é emprestado: a linha em
`home_player` guarda o nível real, que não sobe nos testes. Regras em
`src/modules/players/gm.ts`.

## Banimentos

O GM bane pelo jogo, na cidade: em Menu > Banimentos (GM), com o nome do personagem, ou por "Banir jogador", ao chegar perto dele. O servidor confere
se quem pede é GM. Regras em `src/modules/bans/ban.service.ts`:

- a conta inteira fica fora até a data (`ban_until`) e quem está online cai na hora;
- com "Banir também o IP", a rede de onde a conta jogou por último também fecha, por no máximo
  30 dias: a operadora de celular divide o mesmo IP entre muita gente e depois o passa a outro;
- em IPv6 vale o bloco /64, que é o que uma casa ou um celular recebe;
- não dá para banir um GM nem fechar o IP de onde o próprio GM está jogando;
- quem já está online no mesmo IP sai em até um minuto.

Se um GM ficar preso do lado de fora, libere pelo Neon:
`update home_customuser set ban_address = null, ban_address_until = null;`

## Mundo online (/ws)

Todos os jogadores se conectam ao mesmo servidor pela internet. A conexão é um
WebSocket, porque o servidor precisa mandar a posição dos outros jogadores
várias vezes por segundo, e o jogo fica ouvindo o tempo todo.

1. O jogo abre `wss://<servidor>/ws` e manda
   `{"t":"hello","token":"<token do login>","playerId":12}`.
2. O servidor confere o token e se o personagem é da conta, e responde
   `welcome` com a posição inicial e quem já está na cidade.
3. O jogo manda `move` (x, y, direção, andando ou parado) até 10 vezes por
   segundo; o servidor manda `state` com os outros da cidade até 10 vezes por
   segundo, só quando alguém se mexeu, além de `joined`, `left` e `chat`.
4. Ao atravessar o portal, `enter_stage` pede para entrar numa fase. O servidor confere o
   nível e começa a contar o tempo. No fim, `stage_result` diz se venceu e
   quantos monstros matou, e o servidor grava a partida com o tempo que ele
   mesmo mediu (`stage_recorded`) e devolve o jogador à cidade.

O que o servidor confere contra trapaça (números em `src/realtime/world-rules.ts`):

- Cada passo precisa caber na velocidade máxima (corrida com dash e uma folga
  para a rede), dentro do mapa e fora das paredes da cidade, sem atravessar
  nenhuma no caminho. Teleporte, parede ou posição fora do mapa: o servidor
  manda `correction` e o jogador volta para onde estava.
- O tempo da fase é medido pelo servidor. Como o jogo pode correr em 2x, a
  vitória conta a partir de 145 segundos. Os abates param em 12 por segundo e em
  3600 por partida, e depois de 10 minutos o tempo não rende mais nada (`stage-run.ts`).
- O perigo de uma fase abre com 8 vitórias nela; depois, cada nível vencido abre
  o seguinte (`danger-rules.ts`).
- Entrar em fases: no máximo 6 vezes a cada 30 segundos.
- O que usa o banco roda uma ação de cada vez por personagem, e com 10 na fila as próximas são recusadas.
- Chat: até 120 caracteres, sem caracteres de controle, no máximo 5 mensagens
  a cada 5 segundos.
- Mensagens só em texto JSON, até 4 KB, no máximo 60 por segundo; quem passa
  disso é desconectado. Sem `hello` em 5 segundos, a conexão cai.
- Um personagem só fica conectado num lugar: entrar de novo derruba a conexão antiga.
- Até 500 conexões ao mesmo tempo. Uma conexão que não responde ao ping cai, e
  uma lenta pula posições em vez de acumular.

As paredes vêm de `world/town/data/hub_layout.json`, o mesmo arquivo que o
Godot usa para desenhar a cidade, copiadas para `src/realtime/town-map.ts`.
Depois de mudar a cidade, rode `npm run sync:town`; um teste avisa se as duas
cópias ficarem diferentes.

Cada personagem tem uma partida aberta por vez, guardada no banco
(`home_activepvecombat`), e ela vale tanto pelo mundo online quanto pelas rotas
HTTP. Se a conexão cair no meio da fase, ou o servidor reiniciar, o jogo encerra
a mesma partida por HTTP; ela paga uma vez só e fica aberta por até 2 horas.
Começar o treino ou a caça offline fecha a partida aberta, sem pagar.

O combate dentro das fases ainda roda no aparelho: o servidor não vê cada golpe,
só limita o resultado. Experiência, ouro e itens são calculados por ele.

## Hospedagem (Render, Railway ou Fly.io)

O servidor é um app Node comum: `npm run build` compila e `npm run start:host`
aplica as migrações (só cria tabelas novas) e sobe a API e o mundo online.
Não precisa de Docker. O `Dockerfile` continua aqui só para quem quiser
hospedar como imagem.

### Migrações no banco remoto

As migrações ficam em `migrations/` e são aplicadas em ordem, uma vez só cada
(a tabela `api_schema_migrations` guarda quais já rodaram). Rodar de novo não
muda nada. Elas criam tabelas novas e, nas tabelas do site (`home_*`), só
acrescentam colunas anuláveis e linhas do jogo; nunca mudam nem apagam o que o
site já tem. Cada migração de conteúdo tem um desfazer em `migrations/undo/`,
que se roda à mão.

- No Render elas rodam sozinhas toda vez que o servidor inicia.
- Para rodar à mão no Neon: coloque a `DATABASE_URL` no seu `.env` e rode
  `npm run migrate`.

| Migração | O que faz |
|---|---|
| 001 | fases (`game_stage`), progresso e histórico de partidas |
| 002 | abre a Cripta e o Pântano |
| 003 | acrescenta Knight, Paladin, Sorcerer e Druid em `home_vocation` se faltarem, e cria `game_stage_open_run` para guardar as partidas em andamento |
| 004 | cria `game_password_reset` para os códigos de "Esqueci a senha" |
| 005 | cria `game_gem_wallet` e `game_gem_ledger` para as gemas |
| 008 | itens e mercadores em `home_item` e `home_npc` (fase 2 do plano) e a versão do conteúdo (`home_content_version`) |
| 009 | vocações e magias do jogo em `home_vocation` (6 colunas novas) e `home_spells` (4 colunas novas e 38 magias) e a árvore de talentos em `home_talent_tree` e `home_talent_node` (fase 3). Gerada por `tools/content/build_vocations_spells_migration.py` |
| 010 | 2 talentos novos em `home_talent_node` (Faro de Caçador e Regeneração), que substituem as melhorias de depois da caçada. Gerada pelo mesmo script |
| 011 | 3 fases novas em `game_stage`: Mina Abandonada, Caverna de Cristal e Campo de Cinzas |
| 012 | tarefas diárias: cria `home_daily_task` (8 tarefas) e `home_daily_task_progress` |
| 013 | criatura do dia: cria `home_daily_creature` (6 famílias de monstros) |
| 014 | níveis de perigo: cria `home_stage_danger` e a coluna `danger` em `game_stage_open_run` |
| 015 | experiência no servidor: copia o nível do save para `home_player` uma vez (sem tabela ou coluna nova) |
| 016 | treino parado: cria `home_idle_training` |
| 017 | forja: cria `home_forge_upgrade` |
| 018 | encantamentos: cria `home_enchantment` |
| 026 | gemas em `home_account.coins` (por conta) e `home_gold_ledger`, código de senha em `home_customuser`; as `game_*` antigas ficam paradas |
| 027 | fases em `home_location`, monstros em `home_monster`, partidas em `home_pvecombatlog`; as `game_stage*` ficam paradas. Gerada por `tools/content/build_stages_migration.py` |
| 028 | talentos em `home_player_talent`; o save deixa de ser um JSON e `game_player_state` fica parada |
| 029 | confere as cópias e apaga as 8 tabelas `game_*` e a `home_stage_danger` |
| 030 | `home_monsterloot`: o que cada monstro e chefe solta; os 6 monstros que faltavam |
| 031 | quatro fases novas, com 6 monstros, 4 chefes e o que cada um solta |
| 032 | a conta do personagem Mestre Shadown vira GM (`account_type` 4) |
| 033 | as lojas vendem mais 26 itens e os chefes das fases 100 e 120 soltam, raramente, os 78 que não tinham de onde vir |
| 034 | `home_player.dust`: o pó dos itens desmanchados, gasto na forja |
| 035 | equipamento e encantamento duram 40 usos: cria `home_equipmentwear` e a coluna `home_enchantment.uses_left` |
| 036 | forja até +10 e subida de raridade (`home_forge_upgrade.rarities_gained`) |
| 037 | banco com rendimento (`home_player.bank_gold` e `bank_interest_day`) e as 3 chaves dos baús em `home_item` |
| 038 | a raridade passa a ser de cada peça: coluna `rarity` em `home_inventoryitem`, `home_equipmentitem` e `home_marketitem` |
| 039 | as chaves dos baús de madeira, ferro e platina em `home_item` |
| 040 | só índices: consultas mais rápidas, e nome de personagem, nome de guilda e e-mail que não repetem nem trocando maiúsculas |
| 041 | "Continuar conectado": cria `home_remembered_login`, um aparelho por linha |
| 042 | o ataque das armas do começo, para feiticeiros e druidas terem chance nos duelos |
| 043 | nove monstros novos (lobo, três esqueletos, mago ceifador, lich, louva-a-deus e dois dragões), onde vivem e o que cada um solta |
| 044 | dois trajes com desenho próprio, só do Paladino |
| 045 | 18 monstros com desenho próprio: ursos polares, orcs, anões, elfos, a formiga gigante, o behemoth de lava e o demônio do abismo, com o que cada um solta |
| 046 | a Fortaleza dos Anões (nível 110), o Rei Durgan e o que cada um solta lá |
| 047 | o Acampamento Orc (nível 28), o Chefe Urzok e o que cada um solta lá |
| 048 | 6 monstros novos em fases que já existem (três slimes, o golem de pedra e dois chacais), com o que cada um solta, e o nome novo de três chefes |
| 049 | o Templo Submerso (nível 130), o Rei Afogado, cinco monstros novos do mar e o que cada um solta lá |
| 050 | caça offline: a coluna `stage_key` em `home_idle_training` diz em qual fase o personagem caça |
| 051 | elementos: `protecao_elementos` em `home_item` diz de que cada peça protege, e as bugigangas ganham lugar em `home_equipment` (`trinket_id`) |
| 052 | elemento das armas: preenche `dano_elemental` em `home_item` nas 50 armas e munições elementais |
| 053 | menos tipos de monstro por fase: muda só as quantidades em `home_locationmonster` |
| 054 | banimento por IP: `last_address`, `ban_address` e `ban_address_until` em `home_customuser` |
| 055 | campos físicos e supremas: 12 magias novas em `home_spells` |
| 056 | suportes e supremas da segunda lista: 30 magias novas e 15 antigas desligadas em `home_spells` |
| 057 | bestiário, VIP e troca de gemas: `last_used_day` em `home_playerpotionusage` e o item `gem`, desligado |
| 058 | só poções de vida e de stamina, e só com a alquimista |
| 059 | pontos de treino: coluna `training_points` em `home_player` |
| 060 | a história da Mestra Iara: 26 capítulos em `home_quest`, com os prêmios em `home_quest_rewards` |
| 061 | recados de amigos: coluna `unread` em `home_chatlog` |
| 062 | as novidades desta versão em `home_updatelog` |

### Render com o Blueprint (recomendado)

O arquivo `render.yaml` na raiz do repositório já descreve o serviço, com o
Node do próprio Render e a pasta `tibia-back-end` como raiz.

1. No Render, escolha **New > Blueprint** e selecione este repositório.
2. O Render pede o `DATABASE_URL`: cole ali a conexão do Neon (com
   `?sslmode=require`). O `JWT_SECRET` é gerado sozinho. `RESEND_API_KEY` e
   `MAIL_FROM` podem ficar vazios por enquanto (só o "Esqueci a senha" precisa).
3. Quando terminar, abra `https://<seu-servidor>/health/database`.
4. No jogo, aponte para `https://<seu-servidor>` (passo 4 abaixo).

### Render com um Web Service feito à mão

Se você já criou o serviço pela tela **New > Web Service**, ajuste em
**Settings**:

- **Language / Runtime:** Node (não Docker)
- **Root Directory:** `tibia-back-end`
- **Build Command:** `npm ci --include=dev && npm run build`
- **Start Command:** `npm run start:host`
- **Health Check Path:** `/health`
- **Environment:** `DATABASE_URL` (Neon, com `?sslmode=require`),
  `JWT_SECRET` (texto aleatório com 32 caracteres ou mais), `NODE_ENV=production`,
  `TRUST_PROXY=true`, `NODE_VERSION=22`, `CORS_ORIGIN=*`. O Render já define `PORT`.

Para trocar de Docker para Node o Render pode pedir um serviço novo; nesse caso
apague o antigo e crie pelo Blueprint.

No plano grátis o Render desliga o serviço depois de um tempo parado, e a
primeira conexão seguinte demora alguns segundos.

### Deploy automático do servidor e do site

Depois que os testes passam na `main`, `.github/workflows/site.yml` publica o
servidor (só quando `tibia-back-end/` mudou), espera o `/health` mostrar o
commit novo e então publica o site. Se o servidor falhar, o site não é trocado.

Para ligar, uma vez só:

1. No Render, abra o serviço do servidor, vá em **Settings > Deploy Hook** e
   copie o endereço. Faça o mesmo no serviço do site do jogo.
2. No GitHub, em **Settings > Secrets and variables > Actions > New repository
   secret**, crie `RENDER_API_DEPLOY_HOOK` (servidor) e
   `RENDER_SITE_DEPLOY_HOOK` (site) com esses endereços.
3. Se o endereço do site não for `https://tibia-shadown-jogo.onrender.com`, crie
   na mesma tela, aba **Variables**, `SITE_URL` com o endereço certo.
4. Para testar, em **Actions > Site > Run workflow**, deixe o campo vazio.

O endereço do hook permite publicar o serviço: trate como senha e nunca coloque
em arquivos do repositório.

### Outros serviços

O mesmo vale para Railway ou Fly.io: pasta `tibia-back-end`, os comandos de
build e início acima e as mesmas variáveis de ambiente (nunca no código).
Confira `https://<seu-servidor>/health/database` e `https://<seu-servidor>/online`.
No jogo, troque `tibia/api/base_url` em `project.godot` (ou `user://api.cfg`)
pelo endereço `https://<seu-servidor>`. O jogo troca sozinho para `wss://` no online.

Os três serviços aceitam WebSocket. O servidor manda um ping a cada 25
segundos para a conexão não cair por inatividade.

Se preferir Docker, para testar a imagem no seu computador:

```bash
docker build -t tibia-back-end .
docker run --env-file .env -p 3333:3333 tibia-back-end
```

## Proteção dos dados

- Senhas no mesmo formato do site (`pbkdf2_sha256` do Django), comparadas em
  tempo constante. As contas do site entram no jogo com a mesma senha.
- Token JWT assinado com `JWT_SECRET`, válido por 24 horas, só HS256. Ele leva uma
  marca da senha: trocar a senha termina os logins antigos. Conta banida ou
  desativada no site perde o acesso em até 30 segundos.
- Cada personagem, save, bolsa e partida só pode ser lido ou alterado pela
  conta dona dele (403 para os outros).
- Login e cadastro: no máximo 10 tentativas a cada 15 minutos por endereço
  (`AUTH_RATE_LIMIT`). Por e-mail, venha de onde vier: 100 logins, 5 pedidos de
  código e 10 trocas de senha a cada 15 minutos. Demais rotas: 300 por minuto.
- Até 2 contas por rede (`ACCOUNTS_PER_ADDRESS`): o cadastro seguinte é recusado enquanto as duas
  tiverem jogado dali por último. Quem já tem conta entra normalmente.
- Toda entrada é validada com zod; campos desconhecidos no progresso são recusados.
- Todo SQL usa parâmetros (`$1`, `$2`), nunca texto colado, contra SQL injection.
- Cabeçalhos de segurança (helmet), CORS configurável, limite de 512 KB por
  requisição e de 256 KB por save.
- "Continuar conectado": o aparelho guarda um código aleatório e, ao abrir o jogo, troca ele
  por um login novo de 24 horas (`POST /auth/resume`). O banco só tem o hash do código. Vale 30
  dias desde o último uso, em até 5 aparelhos, e acaba ao sair da conta ou trocar a senha.
- A API não usa cookies: o login é só o token no cabeçalho `Authorization`, então outro
  site aberto no navegador não consegue agir pela conta do jogador.
- Os logs escondem senhas e tokens; erros internos não mostram detalhes ao cliente.
- Em produção a API recusa subir com `JWT_SECRET` curto ou banco sem `sslmode=require`.
- Contas desativadas ou banidas (`is_active`, `ban_until`) não entram.

### O que fica guardado (cache)

| O quê | Onde | Por quanto tempo |
|---|---|---|
| versão do conteúdo do jogo | memória do servidor | 10 s |
| conteúdo (itens, magias, lojas) | memória do servidor; no navegador com ETag | até a versão mudar |
| lista de fases / o que cada uma solta | memória do servidor e navegador | 1 min / 5 min |
| baús e vocações | navegador | 5 min |
| monstros e itens de cada fase, criaturas do dia | memória do servidor | 1 min |
| recordes de cada fase | memória do servidor | 30 s |
| classificação | memória do servidor | 15 s |
| tabela de duelos | memória do servidor | 30 s, ou até o próximo duelo |
| login conferido | memória do servidor | 30 s |

Tudo o que é de um jogador vai com `Cache-Control: no-store`. Na memória use `TtlCache`
(`src/shared/ttl-cache.ts`); no navegador, `publicFor` (`src/shared/http/cache.ts`).

### O que sai da API

- Toda recusa tem a mesma forma: `{ "error": "CODIGO", "message": "..." }`. Dado inválido traz
  também `issues`, só com o campo e o motivo. O jogo traduz pelo código (`autoload/api/error_text.gd`).
- O que o jogador ainda não ganhou não sai na resposta. O sorteio de uma caçada vai para o jogo
  só ao entrar na fase, porque o jogo precisa mostrar os itens caindo.

### Servidor e banco na mesma região

Cada consulta é uma viagem até o banco. Na mesma região custa 1 ou 2 ms; entre os Estados Unidos
e São Paulo, mais de 100 ms, e encerrar uma fase faz mais de vinte. Para conferir, compare o tempo
de `/health/database` (uma consulta) com o de `/health` (nenhuma).

### Quando algo falha

- Uma consulta que passa de 15 segundos é abandonada: o pedido falha, a mudança é desfeita e a
  conexão é trocada (`QUERY_TIMEOUT_MS`, em `src/database/pool.ts`). As migrações não têm limite.
- Um erro numa parte do mundo online (invasão, arena, posições) vai para o log e o resto continua.

### Pontos em aberto

- O combate das fases roda no aparelho: um jogador que altere o jogo pode dizer
  que venceu sem lutar, dentro dos limites de tempo e de abates acima.
- O limite por endereço usa o cabeçalho `CF-Connecting-IP`, que o Cloudflare na
  frente do Render escreve e o pedido não consegue inventar. Numa hospedagem sem
  Cloudflare, ponha em `TRUST_PROXY` o número de proxies em vez de `true`.
- Os limites por e-mail ficam na memória: zeram quando o servidor reinicia e não
  são divididos entre cópias. O mundo online também é de um processo só.
