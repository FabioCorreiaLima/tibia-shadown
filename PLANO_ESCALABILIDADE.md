# Plano de escalabilidade e continuidade

Escrito em 2026-12-18. Diz como o Tibia Shadown está montado hoje, onde ele
para de aguentar quando crescer e o que fazer em cada etapa. Também diz como
qualquer pessoa (ou outra sessão do Claude) continua o projeto sem depender de
quem escreveu o código. Complementa o `ARQUITETURA_PROJETO.md` e o mapa do
banco em `tibia-back-end/docs/ESQUEMA_BANCO.md`.

## Como está hoje

| Parte | Onde roda | Observação |
|---|---|---|
| Jogo (Godot 4.7, exportado para a web) | Render, site da branch `web-build` | Exportado e publicado pelo CI (`.github/workflows/site.yml`) depois que os testes passam na `main` |
| API e mundo online (Fastify + WebSocket `/ws`) | Render, um único serviço Node no plano grátis | O plano grátis dorme depois de um tempo parado e demora para acordar |
| Banco | Neon Postgres, branch de produção | Backup por branch do Neon antes de cada migração |
| Conteúdo (itens, magias, vocações, talentos) | Tabelas `home_*` | O jogo baixa `/content` só quando `home_content_version` muda |
| Fases | Cenas do Godot + linhas em `home_location` | O servidor mede o tempo e confere a entrada |

O mundo online guarda as sessões na memória do processo (`GameWorld`). O limite
de mensagens também é em memória. Isso é simples e rápido, mas só funciona com
**um** processo da API.

## Onde trava e o que fazer

### Etapa 1: até umas 100 pessoas online ao mesmo tempo

O que já aguenta: um processo Node segura algumas centenas de WebSockets
(`maxConnections` está em 500). O gargalo é o plano grátis.

1. **Plano pago no Render para a API**, para não dormir. Sem isso o primeiro
   jogador do dia espera o servidor acordar.
2. **Testes automáticos em todo PR** (`.github/workflows/testes.yml`): roda os
   testes da API e todos os testes do Godot. Nada entra na `main` com teste
   vermelho.
3. **Publicação automática**: o jogo já é publicado pelo CI. Depois que os
   testes passam na `main`, `.github/workflows/site.yml` exporta o jogo,
   confere a página e o pacote, guarda a exportação por 30 dias (artefato
   `site-<commit>`) e troca os arquivos da `web-build`. Para o Render publicar
   na hora, salve o deploy hook do site como segredo `RENDER_SITE_DEPLOY_HOOK`
   no GitHub (Settings > Secrets and variables > Actions) ou ligue o deploy
   automático da `web-build` no Render. Para voltar a uma versão anterior, rode
   o workflow "Site" à mão (Actions > Site > Run workflow) com o commit
   desejado. Falta ainda ligar o deploy automático da API no Render (o
   `render.yaml` já pede `autoDeploy: true`).
4. **Senha do banco**: a senha do Neon que ficou no commit `43f35f1` precisa ser
   trocada no Neon e atualizada no Render (`DATABASE_URL`). Enquanto isso não
   for feito, quem viu o repositório pode ter o endereço do banco.

### Etapa 2: de 100 a 1.000 online

O que trava: um processo só, conexões do banco e o envio de posições a 10
vezes por segundo para todos da cidade.

1. **Separar a API do mundo online** em dois serviços. A API (login, loja,
   conteúdo) pode ter várias cópias; o mundo continua com uma.
2. **Conexão do banco pelo pooler do Neon** (o endereço com `-pooler`), para
   várias cópias da API não estourarem o limite de conexões. Hoje o pool é de
   10 por processo.
3. **Limites e presença no Redis** (Key Value do Render): limite de requisições,
   quem está online e o chat de guilda passam a valer para todas as cópias.
4. **Cidade em salas**: dividir a cidade em canais de até ~100 pessoas
   ("Cidade 1", "Cidade 2"), como já é feito com as fases. Cada pessoa só
   recebe a posição de quem está no mesmo canal.

### Etapa 3: mais de 1.000 online

1. **Vários servidores de mundo** (um por canal ou por região), com um
   "roteador" que diz em qual o jogador entra. O banco continua um só.
2. **Leituras pesadas fora do banco principal**: rankings e mercado lidos de
   uma réplica de leitura do Neon ou de um cache atualizado a cada minuto.
3. **Arquivos do jogo numa CDN** (o `index.pck` tem 17 MB), e o jogo dividido
   em pacotes por fase, baixados só quando a fase abre.

## Regras que garantem a continuidade

- **Uma fonte para cada dado**: conteúdo do jogo no banco (`home_*`), com
  versão. Nada de copiar tabela em JSON dentro do jogo sem um script que gere.
- **Migrações**: arquivo novo numerado em `tibia-back-end/migrations/`, sem
  `begin`/`commit` (o `migrate.ts` já abre a transação), que pode rodar duas
  vezes sem estragar nada, com o desfazer em `migrations/undo/`. Prefira
  coluna ou tabela nova a mudar o que existe. Atualize o `ESQUEMA_BANCO.md` no
  mesmo PR.
- **Backup antes de publicar migração**: branch do Neon chamada
  `backup-antes-migracao-NNN-AAAA-MM-DD`. Para voltar, restaure a produção a
  partir dela ou rode o `undo` da migração.
- **Conteúdo gerado por script**: fases (`tools/world/build_wild_stages.py`),
  chefes (`tools/sprites/build_wild_boss_data.py` e `build_boss_frames.py`), magias e talentos
  (`tools/content/build_vocations_spells_migration.py`). Mude o script e rode de
  novo; não edite à mão o arquivo gerado.
- **Servidor decide**: tempo de fase, gemas, nível, talentos e chat são
  conferidos na API. Todo sistema novo que dá recompensa passa pela API.
- **Segredos nunca no repositório**: endereço do banco, chaves e senhas ficam
  só no Render.
- **Documentos para quem chega**: `CLAUDE.md` (como trabalhar no projeto),
  `ARQUITETURA_PROJETO.md`, `ESQUEMA_BANCO.md` e este plano.

## Próximas fases do conteúdo

Fases novas seguem o mesmo caminho das fases selvagens: terreno e objetos em
`build_tileset.py`/`build_prefabs.py`, mapa em `build_wild_stages.py`, chefe em
`build_wild_boss_data.py` e a aparência em `build_boss_frames.py` (um monstro do projeto, maior e com a cor da fase), linha em `StageRegistry` e
migração com a fase em `home_location` e seus monstros e chefe em `home_monster` e
`home_locationmonster` (veja a 027).

1. **Mina Abandonada**: trilhos, vagonetes e veios de minério.
2. **Caverna de Cristal**: cristais que brilham e lagos subterrâneos.
3. **Fase de fogo**: um campo de cinzas e fendas de fogo, diferente da Forja
   Vulcânica.

## Sistemas novos, em ordem

A ordem dá prioridade ao que usa o que já existe e mantém o jogador voltando.
Cada um vira um PR pequeno, com tabela nova no banco quando precisar e regra
conferida na API.

| # | Sistema | O que é no Tibia Shadown | Depende de |
|---|---|---|---|
| 1 | Tarefas diárias | 3 missões por dia (matar X, terminar fase Y) com gemas e ouro | fases, API |
| 2 | Criatura do dia | Um monstro por dia dá mais experiência e mais itens | lista de monstros |
| 3 | Dificuldade de fase | Níveis de perigo opcionais: monstros mais fortes, mais recompensa | fases |
| 4 | Treino parado | Bonecos da cidade dão um pouco de experiência de habilidade enquanto o jogador fica parado | campo de treino |
| 5 | Chefes diários | Um chefe por dia com recompensa extra uma vez por dia | chefes |
| 6 | Forja | Juntar itens iguais para subir o nível do item | inventário, ferreiro |
| 7 | Encantamentos | Bônus temporários em armas e armaduras | inventário |
| 8 | Guildas | Criar, entrar, sair e nível da guilda com bônus | tabelas `home_guild*` |
| 9 | Mercado entre jogadores | Comprar e vender itens entre jogadores | inventário, `home_market*` |
| 10 | Faixas de nível | Grupos de nível para rankings e eventos | nível |
| 11 | Eventos com tempo | Eventos de fim de semana com ranking por faixa | faixas |
| 12 | Invasão do mundo | Chefe que todos atacam juntos na cidade | mundo online |
| 13 | Duelos ranqueados | Duelos com pontuação e temporada | mundo online |
| 14 | Visuais | Roupas por vocação, padrão e especiais | personagem |
| 15 | Fidelidade | Bônus pequenos por dias jogados | conta |

Todos os nomes, textos e desenhos são do Tibia Shadown. As ideias vieram de
listas de sistemas comuns em jogos do gênero.
