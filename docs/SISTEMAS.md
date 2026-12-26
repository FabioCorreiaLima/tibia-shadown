# Sistemas do jogo

Quem decide é sempre o servidor. Cada seção diz o arquivo com os números, em `tibia-back-end/src/`. Ao mudar um número lá, mude aqui também.

## Moradores da cidade

| Morador | O que faz |
|---|---|
| Guarda Rui | Fases e caça offline |
| Mercador Bruno | Loja geral, mercado dos jogadores, troca de gemas por ouro e catálogo de itens |
| Ferreira Tália | Armas e armaduras, forja e conserto |
| Maga Selene | Varinhas, bastões, livros e encantamentos |
| Alquimista Nádia | Poções de vida e de stamina, pergaminhos, corda e tocha |
| Banqueira Odete | Banco, baús e roleta |
| Mestra Iara | Missões, ouro do dia, tarefas, ranking, duelos e fidelidade |
| Caçador Davi | Bestiário (monstros e chefes) e catálogo de itens |
| Viajante Caio | Trajes e histórias |
| Sacerdotisa Lúcia, Aventureiro Téo | Conselhos e dicas |

## Nível e experiência

- Para passar do nível N são precisos N × 5 de experiência. O máximo é 400.
- Uma fase paga, por monstro, 0,225 × (1 + (nível da fase − 1) ÷ 40). A de nível 41 paga o dobro das primeiras.
- Um ponto de talento a cada 2 níveis.

`modules/stages/run-experience.ts`

## Pontos de treino

Sobem só o ataque e a defesa, em Menu > Treino. Não dão experiência.

| De onde vêm | Pontos |
|---|---|
| Fase | 1 a cada 40 monstros, mais 10 pela vitória; +10% por nível de perigo |
| Campo de treino | 5 por hora, até 12 horas |
| Missões | 17 a 60 cada |

Cada um tem 50 passos. O primeiro custa 10 pontos e cada passo seguinte custa 5 a mais.

| | Por passo | No máximo |
|---|---|---|
| Ataque | +0,5% de dano causado | +25% |
| Defesa | −0,3% de dano recebido | −15% |

Nos duelos, cada passo dá +0,5% de ataque ou +0,3% de defesa.

`modules/skills/skill-rules.ts`, `modules/idle-training/idle-training-rules.ts`

## Missões

A Mestra Iara conta a história de Sombraval em 26 capítulos, do nível 1 ao 130, um de cada vez. Cada um pede para derrotar monstros, vencer uma fase ou vencê-la num nível de perigo. O que você já fez antes conta. O prêmio é ouro, experiência, pontos de treino e, em alguns, poções ou chaves de baú.

Os capítulos ficam na tabela `home_quest` do banco. `modules/quests/quest.service.ts`

## Ouro

- O personagem começa com 300.
- Cada monstro da fase vale 0,5, com mais 25% por nível de perigo.
- A primeira vitória do dia na fase do chefe do dia dá 100, e mais nas fases altas.
- **Banco:** o ouro guardado rende 1% por dia, até 1.000 por dia. Quem fica fora recebe no máximo 30 dias.

`modules/gold/gold.service.ts`, `modules/bank/bank.service.ts`

## Gemas

| De onde vêm | Gemas |
|---|---|
| Boas-vindas, uma vez por conta | 30 |
| Tarefas do dia | 4 a 18 cada |
| Invasão vencida | 3 |

As fases não dão gemas: pagam experiência, ouro, itens e pontos de treino.

Gastam gemas: levantar na fase (15), fundar guilda (20), trajes, compras no mercado e o VIP. Mais gemas: [comprar com Pix](#comprar-gemas-com-pix) ou, com ouro, de outros jogadores na [troca de gemas](#troca-de-gemas-por-ouro).

`modules/gems/gem.service.ts`

## VIP

Vale para todos os personagens da conta e se compra com gemas, em Menu > VIP. Comprar de novo soma os dias.

| Plano | Gemas |
|---|---|
| 7 dias | 300 |
| 30 dias | 1.000 |

| | Sem VIP | Com VIP |
|---|---|---|
| Stamina máxima | 30 | 60 |
| Um ponto de stamina a cada | 10 minutos | 5 minutos |
| Experiência nas fases | normal | +10% |
| Ofertas no mercado ao mesmo tempo | 10 | 20 |

O VIP dá tempo e conforto, nunca dano ou defesa. Sem gastar dinheiro, as gemas vêm das tarefas do dia, da invasão, da roleta e da troca por ouro.

`modules/vip/vip-rules.ts`, `modules/stamina/stamina-rules.ts`

## Comprar gemas com Pix

Em Menu > VIP > Comprar gemas. O jogo mostra o QR code e o código para copiar, que valem 30 minutos, e as gemas entram sozinhas depois do pagamento.

| Pacote | Preço |
|---|---|
| 300 gemas | R$ 9,90 |
| 1.000 gemas | R$ 29,90 |
| 3.500 gemas | R$ 89,90 |

São até 10 pedidos por dia. Enquanto o Mercado Pago não estiver ligado no servidor, a loja aparece fechada: veja [como ligar](../tibia-back-end/README.md#venda-de-gemas-por-pix).

`modules/gem-shop/gem-shop-rules.ts`

## Troca de gemas por ouro

Um jogador põe gemas à venda por ouro e outro compra a oferta inteira, com o Mercador Bruno ou pela janela do VIP.

- Abre no nível 10, como o mercado. São até 5 ofertas por personagem, de 5 a 5.000 gemas cada.
- O preço é de quem vende, até 1.000.000 de ouro. A troca fica com 5% do ouro.
- As gemas saem da conta ao entrar na oferta e voltam se ela for retirada. A oferta não vence.

`modules/gem-exchange/gem-exchange.service.ts`

## Bestiário

O jogo conta quantos de cada monstro o personagem venceu nas fases. Cada passo paga uma vez e deixa os golpes dele mais fortes contra aquele monstro.

| Abates | Dano contra ele | Ouro |
|---|---|---|
| 100 | +1% | 50 |
| 500 | +3% | 150 |
| 2.000 | +5% | 400 |

O dano não se soma: no fim são 5%. O ouro é o das primeiras fases e cresce com o nível da fase onde o monstro vive, como a experiência. Chefes e caça offline não contam. O prêmio se pega com o Caçador Davi; o dano vale assim que o passo é alcançado.

`modules/bestiary/bestiary-rules.ts`

## Poções

Só a Alquimista Nádia vende; os monstros não soltam mais. As de vida também saem na roleta.

| Poção | Ouro | O que faz |
|---|---|---|
| Vida | 45 | Recupera 40% da vida |
| Forte de Vida | 115 | Recupera 80% da vida |
| Stamina | 500 | +10 de stamina, uma por dia |

As de vida são só para a arena do chefe da invasão: o botão da poção aparece na tela e descansa 10 segundos entre uma e outra. Nas fases não se usa poção. A de stamina se bebe na mochila, e só quando a stamina não está cheia.

`world/raid_arena/potion_button/`, `modules/potions/potion.service.ts`

## Perigo

Cada fase pode ser jogada do perigo 0 (normal) ao 10. O perigo de uma fase abre depois de **8 vitórias** nela; depois, vencer um nível abre o seguinte. Quem já tinha vencido um nível de perigo não perde nada. O cartão da fase mostra quantas vitórias faltam.

Cada nível dá aos monstros 30% a mais de vida e 15% a mais de dano. Em troca, dá 25% a mais de experiência, itens melhores e mais chaves.

`modules/stages/danger-rules.ts`

## Velocidade 2x

O botão "1x / 2x", ao lado da pausa, faz a caçada correr duas vezes mais rápido: o relógio, os monstros que chegam e os seus golpes. É a mesma caçada, com os mesmos monstros e o mesmo pagamento, em 2 minutos e meio em vez de 5. Pausa, escolha de magia e janelas ficam na velocidade normal.

`world/arena/hunt_speed/hunt_speed.gd`; o servidor aceita a vitória a partir de 145 segundos (`modules/stages/stage-run.ts`).

## Itens que caem

- Cai um item a cada 24 a 72 monstros, até 6 por fase. O nível dos itens acompanha o nível da **fase**: de 15 abaixo a 3 acima.
- O chefe solta 2 itens, de 5 níveis abaixo a 10 acima, material e, às vezes, uma chave.
- A **raridade é da peça**, sorteada quando ela cai:

| Raridade | Chance normal | A mais nos atributos |
|---|---|---|
| Comum | 60% | nada |
| Incomum | 25% | 5 a 10% |
| Raro | 10% | 10 a 20% |
| Épico | 4% | 20 a 30% |
| Lendário | 1% | 30 a 45% |

Chefes e perigo maior aumentam a chance das melhores.

`modules/inventory/item-quality.ts`, `modules/inventory/loot-odds.ts`

## Mochila

São 20 espaços. Um item **travado** não pode ser vendido, gasto nem desmanchado. **Desmanchar** destrói o item e dá pó, usado na forja.

## Filtro de itens

No catálogo de itens (Menu > Itens e filtro), toque num item e escolha "Vender ao fim da caçada". No fim da fase ou da caça offline ele vira ouro, pelo preço do mercador, em vez de ocupar a mochila. Peça incomum, rara, épica ou lendária nunca é vendida assim.

`modules/loot-filter/loot-filter.service.ts`

## Forja

Cada nível soma 10% ao ataque, à defesa e à armadura do item. Se a tentativa falha, o nível fica como estava, mas o ouro e o pó são gastos.

| Para o nível | +1 | +2 | +3 | +4 | +5 | +6 | +7 | +8 | +9 | +10 |
|---|---|---|---|---|---|---|---|---|---|---|
| Ouro | 300 | 600 | 1.200 | 2.000 | 3.000 | 3.500 | 4.000 | 4.500 | 5.000 | 6.000 |
| Pó | 20 | 50 | 100 | 200 | 400 | 450 | 500 | 550 | 600 | 700 |
| Chance | 100% | 85% | 70% | 55% | 40% | 40% | 35% | 30% | 30% | 25% |

No +10, a peça vestida pode subir de raridade. Sempre dá certo e o nível não se perde:

| Para | Incomum | Raro | Épico | Lendário |
|---|---|---|---|---|
| Ouro | 2.000 | 4.000 | 8.000 | 15.000 |
| Pó | 300 | 600 | 1.200 | 2.400 |

`modules/forge/forge-rules.ts`

## Desgaste e conserto

Um equipamento tem 40 usos. Cada fase terminada, caça offline ou invasão gasta 1. Com 0 ele deixa de valer até ser consertado. O conserto custa, por uso perdido: comum 1, incomum 2, raro 4, épico 7 e lendário 12 de ouro.

`modules/wear/wear.service.ts`

## Encantamentos

Cada um dura 40 usos, contados à parte dos usos da peça, e pede materiais além do ouro. Uma peça guarda um só.

| Encantamento | Lugar | Efeito | Ouro |
|---|---|---|---|
| Lâmina ardente | Arma | +10% de dano | 400 |
| Fúria elemental | Arma | +20% de dano | 1.500 |
| Mente veloz | Arma | Magias recarregam 10% mais rápido nas fases | 1.000 |
| Golpe amplo | Arma | +15% de área das magias nas fases | 700 |
| Pele de pedra | Corpo | +3 de defesa | 400 |
| Couraça rúnica | Corpo | +8 de defesa | 1.500 |
| Sangue forte | Corpo | +40 de vida | 400 |
| Bênção vital | Corpo | Recupera vida durante a fase | 1.000 |
| Passo leve | Corpo | +10% de velocidade nas fases | 700 |

`modules/enchantments/enchantment-rules.ts`

## Baús

Os chefes soltam as chaves. A chance aumenta com o perigo.

| Baú | Chave cai em fases de nível | Chance | Níveis do item |
|---|---|---|---|
| Madeira | 1 ou mais | 30% | 1 a 24 |
| Ferro | 20 ou mais | 30% | 25 a 49 |
| Bronze | 40 ou mais | 30% | 50 a 100 |
| Prata | 60 ou mais | 30% | 101 a 200 |
| Ouro | 90 ou mais | 10% | 201 a 300 |
| Platina | 120 ou mais | 4% | 301 a 400 |

Todo baú dá também ouro e pó.

`modules/chests/chest-rules.ts`

## Roleta

São 10 giros por dia, somando as três: Simples (200 de ouro), Grande (2.000) e Real (20.000). Prêmios: ouro, gemas, pó, experiência, poções e chaves. A janela mostra a chance de cada um.

`modules/roulette/roulette-rules.ts`

## O que cada nível abre

| Nível | Abre |
|---|---|
| 1 | Fases (cada uma pede o seu nível), treino, tarefas, banco, forja, baús, roleta e invasão |
| 10 | Mercado dos jogadores e duelos |
| 20 | Fundar uma guilda ou pedir para entrar numa |
| 30 | Caça offline |

Quem já está numa guilda ou já saiu para caçar continua, e retirar uma oferta do mercado é sempre livre. Os níveis do mercado e dos duelos dificultam passar ouro e gemas de contas novas para uma principal.

`modules/players/unlock-rules.ts`

## Lojas e catálogo

- Cada loja vende os seus itens; os mais fortes só caem. A Loja geral (Mercador Bruno) vende o que qualquer outra vende e mostra também os itens que só caem em caçadas, dizendo de qual monstro ou chefe.
- Lojas, catálogo e mercado dos jogadores filtram por tipo de item e por classe.

`ui/scenes/shop_screen.gd`, `items/item_sources.gd`

## Mercado dos jogadores

- Até 10 ofertas por personagem (20 com VIP), em ouro ou gemas, por 7 dias.
- O mercado fica com 5% da venda, no mínimo 1.

`modules/market/market.service.ts`

## Guildas

Fundar custa 20 gemas. São até 30 membros, com pedidos aceitos pelo líder e um chat próprio.

`modules/guilds/guild.service.ts`

## Amigos

Em Menu > Amigos: convide pelo nome do personagem, veja quem está online e mande recados, que chegam mesmo com o amigo fora do jogo. Cada personagem tem até 50 amigos e 20 pedidos sem resposta. Um recado tem até 200 letras, e são no máximo 200 por dia. O botão Menu mostra quantos pedidos e recados esperam.

`modules/friends/friend.service.ts`

## Duelos e arena

- Valem para personagens da mesma faixa de nível: 1–9, 10–29, 30–49, 50–100, 101–200, 201–300 e 301–400.
- **Duelo automático:** o servidor luta sozinho. **Arena:** os dois andam, atacam e usam magias por até 2 minutos.
- 10 lutas por dia, no máximo 3 contra a mesma pessoa. A vitória dá 3 pontos e 20 de ouro; o empate, 1 ponto. A temporada dura um mês.

`modules/duels/duel.service.ts`, `realtime/arena-rules.ts`

## Eventos

Horário de Brasília.

| Evento | Quando | O que dá |
|---|---|---|
| Invasão da cidade | Todo dia, 12h às 13h e 21h às 22h | Limpe a praça e vença o chefe no portal vermelho: 150 de ouro e 3 gemas; sem a vitória, 60 de ouro para quem ajudou |
| Hora dourada | Todo dia, 20h às 21h | 50% a mais de experiência nas fases |
| Chuva de ouro | Sábado e domingo, 14h às 17h | 50% a mais de ouro nas fases |

As gemas da invasão são só de quem feriu o chefe. Na arena dele, todos lutam contra o mesmo chefe, e a vida cresce a cada um que entra.

`modules/events/timed-events.ts`, `realtime/raid-rules.ts`, `realtime/world-raid.ts`

## Fidelidade

Cada 7 dias em que a conta joga valem um nível, até 10. Não precisam ser seguidos. Cada nível dá 1% a mais de experiência e um título novo.

`modules/loyalty/loyalty.service.ts`

## Trajes

Só mudam a aparência. Custam de 15 a 80 gemas com o Viajante Caio, e alguns são de uma vocação só.

## Novidades

Menu > Novidades mostra o que mudou em cada versão. Cada versão é uma linha em `home_updatelog` com `update_type = 'game'`.

## Sugestões dos jogadores

O jogador manda sugestão, problema ou elogio pelo próprio jogo, até 10 por dia. Tudo fica na tabela `home_feedback`.

## Conta de GM

Para testes: todas as fases abertas, nível 400 emprestado, sem perder vida e sem gastar stamina. Como marcar uma conta está em [Servidor e API](../tibia-back-end/README.md#conta-de-gm-testes).

## Banimentos

O GM bane em Menu > Banimentos (GM), na cidade, com o nome do personagem, ou por "Banir jogador", ao chegar perto dele. Só a conta de GM vê os dois. Vale por 1, 7 ou 30 dias ou para sempre (10 anos). Pode fechar também o IP, por no máximo 30 dias. Detalhes em [Servidor e API](../tibia-back-end/README.md#banimentos).
