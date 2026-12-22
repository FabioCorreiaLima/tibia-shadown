# tibia-back-end

API em Node.js + TypeScript que liga o Tibia Shadown ao banco PostgreSQL (Neon)
que o site já usa, e servidor do mundo online, no mesmo processo. Ela lê as tabelas do site (`home_*`), acrescenta a elas só colunas
anuláveis e linhas novas do jogo (itens, vocações, magias, talentos), e cria as tabelas de que o jogo precisa (fases e partidas).

## Como rodar

```bash
cd tibia-back-end
npm install
cp .env.example .env      # coloque aqui a sua DATABASE_URL e um JWT_SECRET
npm run migrate           # aplica as migrações no banco do .env (só tabelas novas)
npm run dev               # API em http://localhost:3333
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
  shared/                  erros, autenticação, paginação, hash de senha do Django
  modules/<módulo>/
    *.repository.ts        contrato (interface) e tipos do módulo
    *.pg-repository.ts     implementação com SQL parametrizado
    *.memory-repository.ts implementação em memória para os testes
    *.service.ts           regras do jogo, sem HTTP e sem SQL
    *.routes.ts            rotas Fastify e validação da entrada
  container.ts             único lugar que liga repositórios e serviços
  app.ts                   monta o app (plugins, segurança, rotas)
  server.ts                sobe o servidor
  realtime/                mundo online: protocolo, regras, GameWorld e a rota /ws
migrations/                SQL das tabelas novas, aplicado por `npm run migrate`
tests/                     testes com vitest e um servidor em memória para o Godot
```

As camadas só conversam para baixo: rota → serviço → repositório. Os serviços
recebem os repositórios pelo construtor, então os testes trocam o banco por
memória sem mudar nenhuma regra.

### Mudanças que mexem em várias coisas de uma vez

Quando uma ação move dinheiro e itens juntos (vender, comprar ou cancelar no
mercado), o serviço roda todos os passos dentro de `uow.run(tx => ...)` e passa
o `tx` para cada repositório. Os métodos que mudam carteira (`grant`, `spend`),
bolsa (`update`, e `give`/`take` no serviço) e mercado aceitam esse `tx`
opcional: sem ele, cada um abre a própria transação, como antes; com ele, tudo
confirma ou volta junto (`inTransaction` em `database/unit-of-work.ts`).

- As carteiras dos dois lados são travadas na ordem do id do personagem, para
  duas compras cruzadas não ficarem esperando uma pela outra. Se o Postgres
  ainda assim desfizer uma transação por espera mútua, o `PgUnitOfWork` tenta
  de novo (até 3 vezes).
- Nos testes, `MemoryUnitOfWork` faz o mesmo papel: roda uma mudança por vez e,
  se algo falhar no meio, volta os repositórios em memória como estavam
  (`tests/market-transactions.test.ts` simula falhas em cada passo).
- Forja, encantamento, guilda e compra/venda com NPC ainda usam passos
  separados com estorno; o próximo passo é levá-los para o mesmo modelo.

## Rotas

| Método | Rota | Login | O que faz |
|---|---|---|---|
| GET | /health | não | estado da API e do banco |
| POST | /auth/register | não | cria login (`home_customuser`), conta (`home_account`) e, com `character`, o primeiro personagem, tudo de uma vez |
| POST | /auth/login | não | entra e devolve o token |
| POST | /auth/forgot-password | não | manda por e-mail um código de 6 números (responde 202 sempre, exista a conta ou não) |
| POST | /auth/reset-password | não | troca a senha com o código (`email`, `code`, `password`) |
| GET | /auth/me | sim | dados da sessão |
| GET | /players | sim | personagens da conta |
| POST | /players | sim | cria personagem com bolsa e equipamento vazios |
| GET | /players/:id | sim | um personagem |
| PATCH | /players/:id/progress | sim | salva vida e mana; nível, experiência, ouro e habilidades só baixam aqui (quem sobe é o servidor) |
| GET/PUT | /players/:id/state | sim | o save, montado das tabelas do personagem; o PUT só grava os talentos (`home_player_talent`) |
| GET | /players/:id/inventory | sim | bolsa |
| GET | /players/:id/equipment | sim | equipamento |
| GET | /players/:id/spells | sim | magias aprendidas |
| GET | /players/:id/stages | sim | progresso nas fases |
| GET | /stages/:stageId/info | não | tempo, ganhos e itens possíveis da fase, com a chance de cada um |
| POST | /players/:id/stages/:stageId/start | sim | começa uma partida e devolve o `runId`; o servidor marca a hora |
| POST | /players/:id/stages/:stageId/runs | sim | encerra a partida com `{runId, cleared, kills}`; tempo, pontos e itens (`loot`, `lootLost`, `items`) vêm do servidor |
| GET | /stages, /stages/:id/leaderboard | não | fases e ranking |
| GET | /vocations | não | vocações |
| GET | /content/version | não | número da versão do conteúdo do jogo (`home_content_version`) |
| GET | /content | não | itens, mercadores, vocações (com a lista de magias), magias e talentos no formato que o jogo lê; o jogo baixa só quando a versão muda |
| GET | /items, /items/types, /items/:id | não | catálogo de itens |
| GET | /monsters, /monsters/:id | não | monstros e loot |
| GET | /npcs, /npcs/:id | não | NPCs e o que compram e vendem |
| GET | /servers, /cities, /locations, /locations/:id | não | mundo |
| GET | /spells | não | magias |
| GET | /market | não | ofertas do mercado |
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
   O código vale 30 minutos, aceita 5 tentativas erradas e um código novo
   cancela o anterior.
3. O jogo manda `POST /auth/reset-password` com e-mail, código e senha nova.
   A senha nova vai para `home_customuser` no mesmo formato do site (Django).

O envio usa o [Resend](https://resend.com). No servidor, defina
`RESEND_API_KEY` e `MAIL_FROM` (um remetente de um domínio verificado no
Resend, por exemplo `Tibia Shadown <nao-responda@seudominio.com>`). Sem essas
duas variáveis, em produção a rota responde 503 e o jogo avisa que a
recuperação ainda não está ligada; em desenvolvimento o código aparece no
console do servidor.

## Conta de GM (testes)

`GM_EMAILS` lista os e-mails das contas que testam o jogo, separados por vírgula. Fica só
nas variáveis do servidor (no Render, em **Environment**), nunca no repositório. Crie a conta
no jogo primeiro e depois ponha o e-mail na lista: o cadastro não confere o e-mail.

Os personagens dessa conta jogam no nível 200, com todas as fases e níveis de perigo
abertos, não perdem vida e batem 10 vezes mais forte. O nível 200 é emprestado: a linha em
`home_player` guarda o nível real, que não sobe nos testes. Tirar o e-mail da lista desfaz
tudo. Regras em `src/modules/players/gm.ts`.

## Mundo online (/ws)

Todos os jogadores se conectam ao mesmo servidor pela internet. A conexão é um
WebSocket, porque o servidor precisa mandar a posição dos outros jogadores
várias vezes por segundo, e o jogo fica ouvindo o tempo todo.

1. O jogo abre `wss://<servidor>/ws` e manda
   `{"t":"hello","token":"<token do login>","playerId":12}`.
2. O servidor confere o token e se o personagem é da conta, e responde
   `welcome` com a posição inicial e quem já está na cidade.
3. O jogo manda `move` (x, y, direção, andando ou parado) até 10 vezes por
   segundo; o servidor manda `state` com todos da cidade 10 vezes por segundo,
   além de `joined`, `left` e `chat`.
4. No portal, `enter_stage` pede para entrar numa fase. O servidor confere o
   nível e começa a contar o tempo. No fim, `stage_result` diz se venceu e
   quantos monstros matou, e o servidor grava a partida com o tempo que ele
   mesmo mediu (`stage_recorded`) e devolve o jogador à cidade.

O que o servidor confere contra trapaça (números em `src/realtime/world-rules.ts`):

- Cada passo precisa caber na velocidade máxima (corrida com dash e uma folga
  para a rede), dentro do mapa e fora das paredes da cidade, sem atravessar
  nenhuma no caminho. Teleporte, parede ou posição fora do mapa: o servidor
  manda `correction` e o jogador volta para onde estava.
- O tempo da fase é medido pelo servidor. Vitória antes de 290 segundos não
  conta, e o número de abates é limitado a 6 por segundo de jogo.
- Chat: até 120 caracteres, sem caracteres de controle, no máximo 5 mensagens
  a cada 5 segundos.
- Mensagens só em texto JSON, até 4 KB, no máximo 60 por segundo; quem passa
  disso é desconectado. Sem `hello` em 5 segundos, a conexão cai.
- Um personagem só fica conectado num lugar: entrar de novo derruba a conexão antiga.
- Até 500 conexões ao mesmo tempo.

As paredes vêm de `world/town/data/hub_layout.json`, o mesmo arquivo que o
Godot usa para desenhar a cidade, copiadas para `src/realtime/town-map.ts`.
Depois de mudar a cidade, rode `npm run sync:town`; um teste avisa se as duas
cópias ficarem diferentes.

Jogando sozinho (sem o mundo online), a regra é a mesma pelas rotas HTTP: a
fase chama `/start` ao abrir, e no fim o jogo só diz se venceu e quantos
monstros matou. O servidor mede o tempo, calcula os pontos e aceita cada
`runId` uma vez só, por até 2 horas. Esses `runId` ficam na memória do
servidor, então uma partida aberta se perde se ele reiniciar, e com mais de
uma cópia do servidor rodando seria preciso guardá-los no banco.

Ainda não conferido pelo servidor: o combate dentro das fases, que continua
rodando no aparelho. Por isso as partidas ainda não dão experiência nem ouro
pelo servidor.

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

### Render com o Blueprint (recomendado)

O arquivo `render.yaml` na raiz do repositório já descreve o serviço, com o
Node do próprio Render e a pasta `tibia-back-end` como raiz.

1. No Render, escolha **New > Blueprint** e selecione este repositório.
2. O Render pede o `DATABASE_URL`: cole ali a conexão do Neon (com
   `?sslmode=require`). O `JWT_SECRET` é gerado sozinho. `RESEND_API_KEY` e
   `MAIL_FROM` podem ficar vazios por enquanto (só o "Esqueci a senha" precisa).
3. Quando terminar, abra `https://<seu-servidor>/health`.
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
Confira `https://<seu-servidor>/health` e `https://<seu-servidor>/online`.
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
- Token JWT assinado com `JWT_SECRET`, válido por 24 horas, só HS256.
- Cada personagem, save, bolsa e partida só pode ser lido ou alterado pela
  conta dona dele (403 para os outros).
- Login e cadastro: no máximo 10 tentativas a cada 15 minutos por endereço
  (`AUTH_RATE_LIMIT`). Demais rotas: 300 por minuto.
- Toda entrada é validada com zod; campos desconhecidos no progresso são recusados.
- Todo SQL usa parâmetros (`$1`, `$2`), nunca texto colado, contra SQL injection.
- Cabeçalhos de segurança (helmet), CORS configurável, limite de 512 KB por
  requisição e de 256 KB por save.
- Os logs escondem senhas e tokens; erros internos não mostram detalhes ao cliente.
- Em produção a API recusa subir com `JWT_SECRET` curto ou banco sem `sslmode=require`.
- Contas desativadas ou banidas (`is_active`, `ban_until`) não entram.

Ponto em aberto: online, o tempo e a pontuação das fases já são do servidor,
mas nível, ouro e o save completo ainda são calculados no aparelho e enviados
pela rota HTTP, que também aceita partidas de quem joga sem o online. A API limita valores absurdos, mas um jogador
que altere o cliente ainda pode mandar números falsos. Para um modo
competitivo, o servidor precisa calcular esses ganhos.
