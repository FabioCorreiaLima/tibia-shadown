# tibia-back-end

API em Node.js + TypeScript que liga o Tibia Shadown ao banco PostgreSQL (Neon)
que o site já usa. Ela lê as tabelas do site (`home_*`) sem alterá-las e cria
só as tabelas novas de que o jogo precisa (fases e partidas).

## Como rodar

```bash
cd tibia-back-end
npm install
cp .env.example .env      # coloque aqui a sua DATABASE_URL e um JWT_SECRET
npm run migrate           # cria as tabelas novas (game_stage, game_stage_progress, game_stage_run)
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

Sem servidor, o jogo continua funcionando offline com o save local.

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
migrations/                SQL das tabelas novas, aplicado por `npm run migrate`
tests/                     testes com vitest e um servidor em memória para o Godot
```

As camadas só conversam para baixo: rota → serviço → repositório. Os serviços
recebem os repositórios pelo construtor, então os testes trocam o banco por
memória sem mudar nenhuma regra.

## Rotas

| Método | Rota | Login | O que faz |
|---|---|---|---|
| GET | /health | não | estado da API e do banco |
| POST | /auth/register | não | cria login (`home_customuser`) e conta (`home_account`) |
| POST | /auth/login | não | entra e devolve o token |
| GET | /auth/me | sim | dados da sessão |
| GET | /players | sim | personagens da conta |
| POST | /players | sim | cria personagem com bolsa e equipamento vazios |
| GET | /players/:id | sim | um personagem |
| PATCH | /players/:id/progress | sim | salva nível, experiência, vida, mana, ouro |
| GET/PUT | /players/:id/state | sim | save completo do jogo (`game_player_state`) |
| GET | /players/:id/inventory | sim | bolsa |
| GET | /players/:id/equipment | sim | equipamento |
| GET | /players/:id/spells | sim | magias aprendidas |
| GET | /players/:id/stages | sim | progresso nas fases |
| POST | /players/:id/stages/:stageId/runs | sim | registra uma partida |
| GET | /stages, /stages/:id/leaderboard | não | fases e ranking |
| GET | /vocations | não | vocações |
| GET | /items, /items/types, /items/:id | não | catálogo de itens |
| GET | /monsters, /monsters/:id | não | monstros e loot |
| GET | /npcs, /npcs/:id | não | NPCs e o que compram e vendem |
| GET | /servers, /cities, /locations, /locations/:id | não | mundo |
| GET | /spells | não | magias |
| GET | /market | não | ofertas do mercado |

Rotas com login esperam o cabeçalho `Authorization: Bearer <token>`.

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

Ponto em aberto: o jogo ainda calcula nível, ouro e pontuação no próprio
aparelho e envia o resultado. A API limita valores absurdos, mas um jogador
que altere o cliente ainda pode mandar números falsos. Para um modo
competitivo, o servidor precisa calcular esses ganhos.
