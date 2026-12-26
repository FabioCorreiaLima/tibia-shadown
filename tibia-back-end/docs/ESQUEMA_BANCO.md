# Esquema do banco (Neon / Postgres)

Mapa das tabelas, colunas e ligações do banco do jogo, lido do banco real em
2026-12-17 (depois da migração `008_items_in_home_tables.sql`). Serve para não
precisar consultar o banco toda vez. Só estrutura: nenhum dado, senha ou
endereço do banco aqui.

**Migração 009 aplicada no Neon em 2026-12-18.** `009_vocations_spells_talents.sql`:

- acrescenta em `home_vocation` 6 colunas anuláveis: `start_health`,
  `start_mana`, `mana_regeneration`, `movement_speed`, `defense` (todas
  `float8`, o que um personagem novo da vocação recebe) e `selection_text text`
  (texto da tela de escolha). O `name` já é a chave do jogo (`knight`...) e o
  `description` continua com o título ("Knight"). A vida e a mana de cada
  personagem continuam em `home_player` (`healthmax`, `manamax`);
- acrescenta em `home_spells` 4 colunas anuláveis: `game_key varchar(64)`
  (único quando preenchido), `cooldown float8`, `damage float8` e
  `effect_data jsonb` (o resto do efeito: `order`, `duration`, `area_radius`,
  `projectile_speed`, `damage_buff_multiplier`, `defense_buff`,
  `speed_buff_multiplier`, `taunt_targets`, `support_target_group`,
  `unlocked_by_default`, `orbit`, `icon`). Reaproveita as que já existem:
  `group` = tipo de lançamento (`target`, `area`...), `effect` = elemento
  (`fire`, `holy`...), `heal_min` e `heal_max` = cura. Insere as 38 magias com 0
  nas colunas `bonus_*` (obrigatórias no site);
- cria `home_talent_tree` (`game_key varchar(32)` PK, `columns`, `rows`,
  `points_per_levels`, todas `smallint!`; uma linha, `main`) e
  `home_talent_node` (`game_key` PK, `tree_key -> home_talent_tree`,
  `game_order`, `title`, `description`, `col`, `row`, `parent_key ->
  home_talent_node`, `level`, `cost`, `branch`, `bonus jsonb`; 15 nós);
- sobe `home_content_version` em 1.

**Migração 010 aplicada** em 2026-12-18: 2 nós novos em `home_talent_node`
(`hunter_instinct` e `regeneration`), 17 no total, e `home_content_version` 3.

**Migração 011 aplicada** em 2026-12-18: 3 linhas em `game_stage`
(`mina_abandonada` nível 72, `caverna_de_cristal` nível 80 e `campo_de_cinzas`
nível 90), 19 fases no total.

**Migração 012 aplicada** em 2026-12-18 (tarefas diárias): cria `home_daily_task` (as tarefas que podem
ser sorteadas, 8 hoje) e `home_daily_task_progress` (as 3 tarefas de cada
personagem por dia e o progresso). Não muda nenhuma tabela que já existe. As
gemas pagas entram em `game_gem_ledger` com `reason = 'daily_task'` e `ref =
'<dia>:<tarefa>'`. Desfazer: `migrations/undo/012_undo.sql`.

**Migração 013 aplicada** em 2026-12-18 (criatura do dia): cria `home_daily_creature`, com as 6 famílias
de monstros do jogo. A API sorteia uma por dia, igual para todos, e ela deixa
experiência em dobro. Não muda nenhuma tabela que já existe. Desfazer:
`migrations/undo/013_undo.sql`.

**Migração 014 aplicada** em 2026-12-18 (níveis de perigo): cria `home_stage_danger` (o maior nível de
perigo que cada personagem venceu em cada fase) e acrescenta a coluna `danger
smallint not null default 0` em `game_stage_open_run`. Nenhum valor existente
muda. Desfazer: `migrations/undo/014_undo.sql`.

**Migração 015 aplicada** em 2026-12-18 (experiência no servidor): não cria tabela nem coluna. Copia
uma vez o nível e a experiência do save (`game_player_state.state.player.stats`)
para `home_player.level` e `home_player.experience`, só onde o save é maior,
com limite no nível 200. Hoje o limite é 400 (`EXPERIENCE_RULES.maxLevel`). Daí em diante, só o servidor sobe esses valores: cada
caçada terminada dá experiência pelas mortes que o servidor contou (0,45 por
morte, mais 25% por nível de perigo), e cada nível L pede L × 5 de experiência.
`home_player.experience` é a experiência dentro do nível atual, como o jogo mostra.
Desfazer: voltar os dois valores pela branch de backup do Neon (`migrations/undo/015_undo.sql`).

**Migração 016 aplicada** em 2026-12-18 (treino parado): cria `home_idle_training`, com no máximo um
treino aberto por personagem. Nenhuma tabela existente muda. Desfazer:
`migrations/undo/016_undo.sql`.

**Chefe do dia (sem migração):** o bônus do chefe do dia entra em
`game_gem_ledger` com `reason = 'daily_boss'` e `ref` = o dia (`AAAA-MM-DD`,
horário de Brasília). O índice único de (player_id, reason, ref) garante um
pagamento por dia. A fase do dia é sorteada pela API entre as fases que o
nível do personagem abre; nada mais é guardado.

**Migração 017 aplicada** em 2026-12-18 (forja): cria `home_forge_upgrade`, o nível de forja
(+0 a +5) de cada item de cada personagem. Cada tentativa gasta gemas em `game_gem_ledger`
com `reason = 'forge'` (`ref` único por tentativa); se o nível não puder ser salvo, as gemas
voltam com `reason = 'forge_refund'`. Nenhuma tabela existente muda. Desfazer:
`migrations/undo/017_undo.sql`.

**Migração 018 aplicada** em 2026-12-18 (encantamentos): cria `home_enchantment`, quando
termina cada encantamento de cada personagem. As gemas vão para `game_gem_ledger` com
`reason = 'enchantment'`. Nenhuma tabela existente muda. Desfazer:
`migrations/undo/018_undo.sql`.

**Migração 019** em 2026-12-18 (ouro no servidor): cria `home_gold_ledger`, o
histórico do ouro de cada personagem, e passa a usar `home_player.balance` como o
ouro atual. Copia uma vez o ouro salvo no jogo (`game_player_state.state`, ouro na
mão mais o do banco) com `reason = 'from_save'` e `ref = 'migration-019'`.
Acrescenta `currency varchar(8)! default 'gems'` em `home_marketitem` e
`home_markettransactionlog` (`gold` ou `gems`; ofertas antigas ficam em gemas).
A forja e os encantamentos passam a gastar ouro (`reason = 'forge'`,
`'forge_refund'`, `'enchantment'` em `home_gold_ledger`). Fundar guilda continua em
gemas. Desfazer: `migrations/undo/019_undo.sql`.

**Migração 020** em 2026-12-18 (encantamentos com materiais): acrescenta
`item_key varchar(64)` em `home_enchantment` (o item em que o encantamento está) e 6
itens novos em `home_item` (`game_order` 107 a 112, `item_type = 'material'`):
brasa_eterna, presa_afiada, fragmento_de_granito, cristal_do_eco, seiva_rubra e
po_de_osso_bento. As fases onde cada material cai ficam na coluna do site
`dropa_de` (chaves das fases, separadas por vírgula). Sobe `home_content_version`.
Nenhuma linha existente muda. Desfazer: `migrations/undo/020_undo.sql`.

**Migração 021** em 2026-12-18 (mochila e equipamentos no servidor): copia uma vez
a mochila e os itens vestidos de cada save (`game_player_state.state.player.inventory`)
para `home_inventoryitem` (na ordem da mochila, em `inventory_slot`) e
`home_equipmentitem`, e aponta a coluna certa de `home_equipment` para cada item
vestido. Quem não tinha mochila no save recebe o kit inicial. Só mexe em
personagens sem nenhum item nessas tabelas (elas estavam vazias), então nenhuma
linha existente muda. A partir daqui o save do jogo não guarda mais a mochila, e
personagens novos recebem o kit inicial e 300 de ouro (`reason = 'starter'`) já
no banco. Desfazer: `migrations/undo/021_undo.sql`.

**Mantenha atualizado:** todo PR que muda o banco (arquivo novo em
`tibia-back-end/migrations/`) atualiza este arquivo no mesmo PR.

**Migração 024 aplicada** em 2026-12-19 (magias da lista Tibia Chronicles): atualiza as
magias de ataque em `home_spells` e acrescenta 3 colunas anuláveis: `damage_min float8` e
`damage_max float8` (a faixa de dano da lista; `damage` continua sendo o número que o jogo
usa, a média vezes 4) e `power_ups text` (o texto das estrelas). Reaproveita as colunas que
já existiam (`name`, `spell_words`, `vocation`, `level`, `mana`, `group`, `effect`, `cooldown`,
`damage`, `effect_data`). As linhas do jogo (`game_key` preenchido) são atualizadas ou criadas
(12 magias novas, 50 linhas do jogo no total, 38 ativas hoje e 39 depois); as 11 magias que
saíram do jogo ficam com `status = false`, nenhuma linha é apagada. Linhas do site
(`game_key` nulo) não mudam. Os tipos de lançamento `chain` e `grenade` são novos valores de
`group`. Sobe `home_content_version`. Desfazer: `migrations/undo/024_undo.sql`.

**Migração 025** (itens da planilha do Fabio): acrescenta
`home_item.dust int` (o "dust" da planilha) e põe os 319 itens da planilha em `home_item`,
usando as colunas que já existiam (`imbuing_slots`, `protecao`, `alcance`, `bonus`,
`equipment_movement_speed_to_travel`, `dropa_de`...). Cada item que um personagem tem na
mochila (`home_inventoryitem`) ou vestido (`home_equipmentitem`) passa a ser o item novo
que ficou no lugar dele (mesmo tipo, uma vocação em comum e o nível mais próximo; a lista
fica em `data/items/old_to_new.json`); o nível de forja, os encantamentos e as ofertas do
mercado acompanham. As 4 lojas passam a vender as listas novas. Os 105 itens antigos saem
de `home_item` (só os que nenhuma linha usa mais). Poções, corda e tocha ficam. Sobe
`home_content_version`. Não dá para desfazer linha a linha: volte pelo backup do Neon
feito antes (`migrations/undo/025_undo.sql`).

**Migração 026** (gemas e código de senha nas tabelas `home_*`, aplicada em
2026-12-21): as gemas passam a ser `home_account.coins`, que já existia: um saldo por conta, dividido
pelos personagens. As `coins` que a conta já tinha ficam e são somadas (linha `site_coins` no
histórico). Acrescenta `home_gold_ledger.currency
varchar(8)! default 'gold'` (o histórico passa a guardar ouro e gemas; o índice único
inclui a moeda) e 4 colunas anuláveis em `home_customuser`: `reset_code_id uuid`,
`reset_code_hash char(64)`, `reset_expires_at timestamptz` e `reset_attempts int`. Copia
saldos e histórico de gemas e confere: se algo não bater, volta tudo. Códigos de senha
abertos na hora não são copiados (valem 30 minutos; é só pedir outro). As tabelas
`game_gem_wallet`, `game_gem_ledger` e `game_password_reset` ficam paradas, sem uso, até
a migração que apaga as `game_*`. Onde as notas acima falam em `game_gem_ledger`, hoje
leia `home_gold_ledger` com `currency = 'gems'`. Desfazer: `migrations/undo/026_undo.sql`.

**Migração 027** (fases nas tabelas `home_*`, aplicada em 2026-12-21; gerada por
`tools/content/build_stages_migration.py`): cada fase vira um lugar (`home_location`) da
cidade nova `Shadown` (`home_city`); os 51 monstros e 19 chefes do jogo entram em
`home_monster` (`race = 'boss'` nos chefes) e `home_locationmonster` diz quais vivem em cada
fase. Partidas terminadas vão para `home_pvecombatlog`; recordes, ranking e nível de perigo
são calculados delas. A partida em andamento fica em `home_activepvecombat`, ligada ao chefe
da fase. Colunas novas: `home_location.game_key varchar(64)` e `status bool! default true`;
`home_monster.game_key varchar(64)`; em `home_pvecombatlog`, `location_id bigint ->
home_location`, `danger smallint`, `score bigint`, `experience_gained bigint` e `gold_gained
bigint`; em `home_activepvecombat`, `run_id uuid` e `danger smallint` (anuláveis). Copia
partidas, recordes e perigos e confere: se algo não bater, volta tudo. Partida em andamento
na hora precisa ser recomeçada. `game_stage`, `game_stage_run`, `game_stage_progress`,
`game_stage_open_run` e `home_stage_danger` ficam paradas, sem uso, até serem apagadas.
Desfazer: `migrations/undo/027_undo.sql`.

**Migração 028** (o save do personagem, aplicada em 2026-12-21): cria
`home_player_talent`, com os talentos que cada personagem pegou, e copia para ela os talentos
da vocação dele no save. Magias liberadas no save vão para `home_spellsplayer`. O resto do
save já tinha lugar: nível, experiência e vocação em `home_player`, mochila e equipamentos nas
tabelas de itens, ouro em `home_player.balance`. A rota `/players/:id/state` passa a montar o
save a partir dessas tabelas. `game_player_state` fica parada, sem uso, até ser apagada.
Desfazer: `migrations/undo/028_undo.sql`.

**Migração 029 aplicada** em 2026-12-22 (fim das tabelas `game_*`): confere mais uma
vez se as cópias estão completas e apaga as 8 tabelas `game_*` e a `home_stage_danger`. Se
faltar algo, não apaga nada. Também atualiza o texto do Inferno de Lich em `home_location`.
As notas das migrações acima falam nas tabelas `game_*` porque elas existiam na época.
Desfazer: `migrations/undo/029_undo.sql` e depois 028, 027 e 026, nessa ordem.

**Migração 030 aplicada** em 2026-12-22 (o que cada monstro solta): enche `home_monsterloot`
com a lista dos 51 monstros e 19 chefes do jogo e dos 6 do Inferno de Lich que faltavam em
`home_monster`. No Inferno de Lich, as criaturas dos elementos ficam com `quantity = 0` em
`home_locationmonster`: aparecem pouco e não soltam itens. Desfazer: `migrations/undo/030_undo.sql`.

**Migração 031 aplicada** em 2026-12-22 (quatro fases novas): só linhas novas. Em
`home_location`: `bosque_das_ruinas` (nível 18), `templo_em_ruinas` (60), `terra_dos_mortos`
(100) e `terra_amaldicoada` (120), 23 fases no total. Em `home_monster`: 6 monstros
(`cultist`, `cursedcultist`, `darkmage`, `skeletonmage`, `vampire`, `vampirenoble`) e 4 chefes
(`crimson_archmage`, `temple_prophet`, `vampire_lord`, `flesh_warlock`), 57 monstros e 23
chefes. Em `home_locationmonster`, quem vive em cada fase; em `home_monsterloot`, o que cada
um solta, pelas regras da 030. Desfazer: `migrations/undo/031_undo.sql`.

**Migração 032** (conta de GM, aplicada no Neon em 22/12/2026): `account_type` passa de 1 para 4
numa única linha de `home_account`, a da conta do personagem Mestre Shadown. Desfazer:
`migrations/undo/032_undo.sql`.

**Migração 033** (todo item tem de onde vir): em `home_npcitemssells`, 26 itens comuns, incomuns e
raros entram no fim das listas do Mercado, do Ferreiro e da Loja de Magia. Em `home_monsterloot`,
coluna nova `any_level` e 78 linhas: os itens que ninguém soltava viram prêmio raro do Lorde Vampiro
(até o nível 200) e do Feiticeiro da Carne (acima disso). Desfazer: `migrations/undo/033_undo.sql`.

**Migração 034** (pó da forja): coluna nova `home_player.dust`. Travar item e o registro de itens
destruídos usam as tabelas que o site já tinha (`home_favoriteinventoryitem`,
`home_favoriteequipmentitem` e `home_itemdestroylog`). Desfazer: `migrations/undo/034_undo.sql`.

**Migração 035** (desgaste): cria `home_equipmentwear`, os usos que restam de cada item gasto de
cada personagem; coluna nova `home_enchantment.uses_left` (os encantamentos ativos ganham 40);
`home_item.max_durability`, que veio da 008 e ninguém usava, passa a 40 em todos os itens que
têm durabilidade. Desfazer: `migrations/undo/035_undo.sql`.

**Migração 036** (forja até +10 e raridade): em `home_forge_upgrade`, tabela do jogo, o limite do
nível passa de 5 para 10, e a coluna nova `rarities_gained` diz quantas raridades o item ganhou
(vazio = nenhuma). Nada do que já foi forjado muda. Desfazer: `migrations/undo/036_undo.sql`.

**Migração 037** (banco e baús): colunas novas em `home_player`, `bank_gold` (ouro guardado) e
`bank_interest_day` (último dia cujo rendimento foi pago); 3 itens novos em `home_item`,
chave_de_bronze, chave_de_prata e chave_de_ouro. O que cada baú dá e quanto o banco rende ficam na
API (`chest-rules.ts` e `BANK_RULES`). Nenhuma linha existente muda. Desfazer:
`migrations/undo/037_undo.sql` (devolve o ouro guardado a cada personagem).

**Migração 038** (raridade de cada peça): coluna nova `rarity` em `home_inventoryitem`,
`home_equipmentitem` e `home_marketitem`. A raridade ganha na forja passa para as peças do
personagem, com os mesmos 25% cada. `home_item.rarity` não muda: ela só diz o quanto o item é
difícil de achar e quanto custa consertar. Desfazer: `migrations/undo/038_undo.sql`.

**Migração 039** (baús por faixa de nível): 3 itens novos em `home_item`, chave_de_madeira,
chave_de_ferro e chave_de_platina. São 6 baús, um por faixa de nível dos itens; as chaves de bronze,
prata e ouro não mudam no banco. Nenhuma linha existente muda. Desfazer: `migrations/undo/039_undo.sql`.

**Migração 040** (índices): nenhuma coluna ou linha muda. Todos os índices dela se chamam `api_home_*`.

- `lower(name)` em `home_player` e `home_guild` e `lower(email)` em `home_customuser`, únicos: "Ana" e
  "ana" não podem existir juntos, nem criados pelo site. Se algum par já existir, a migração não
  renomeia ninguém: faz o índice sem a regra e avisa no log do deploy; a API continua recusando.
- `home_player (level desc, experience desc, id)`: classificação.
- `home_marketitem (created_at desc, id desc)`: mercado.
- `home_pvpcombatlog (timestamp)`, `(attacker_id, timestamp desc)` e `(defender_id, timestamp desc)`: duelos.
- Um por coluna de ligação, só onde faltar (o site pode já ter): dono do personagem, da mochila, do
  equipamento, dos favoritos, das ofertas, das partidas, dos membros de guilda, dos monstros da fase e do
  que cada monstro solta, e as 10 colunas de `home_equipment`.

Desfazer: `migrations/undo/040_undo.sql`.

**Migração 041** ("Continuar conectado"): cria `home_remembered_login`. Nada do que o site já tem
muda. Desfazer: `migrations/undo/041_undo.sql`.

**Migração 042** (armas do começo): muda `equipment_attack` de 16 linhas de `home_item` (armas, flecha e
virote dos níveis 1 a 90) e `equipment_defense` da espada_de_espinho, para feiticeiros e druidas terem
chance nos duelos. Nenhuma coluna ou linha nova, e um valor já mudado à mão fica como está. Desfazer:
`migrations/undo/042_undo.sql`.

**Migração 043** (monstros novos): só linhas novas. Em `home_monster`, 9 monstros (`shadowwolf`,
`skeletonwarrior`, `hornedskeleton`, `skeletonarcher`, `reapermage`, `lich`, `shadowmantis`, `bonedragon`,
`shadowdragon`), 66 no total. Em `home_locationmonster`, 17 linhas: o lobo em `dark_forest` e
`bosque_das_ruinas`; os esqueletos, o ceifador e os dragões em `lich_inferno` e `terra_dos_mortos`; o lich em
`lich_inferno` e `terra_amaldicoada`; o louva-a-deus só em `terra_amaldicoada`. Em
`home_monsterloot`, o que cada um solta, pelas regras da 030. As criaturas dos elementos não aparecem
mais no Inferno de Lich; as linhas delas (`quantity = 0`) ficam sem uso. Desfazer: `migrations/undo/043_undo.sql`.

**Migração 044** (trajes desenhados): coluna `vocation` (anulável) em `home_outfit` e 2 linhas novas:
`arqueiro_celeste` e `arqueiro_espectral` (Paladino).
Desfazer: `migrations/undo/044_undo.sql`.

**Migração 045** (monstros com desenho próprio): só linhas novas. Em `home_monster`, 18, com 84
no total: `frostbear`, `frostshaman`, `frostrider`, `orcwarrior`, `orcarcher`, `orcshaman`, `fireorcknight`,
`fireorcshaman`, `dwarfsoldier`, `dwarfwarrior`, `dwarfgeomancer`, `forgedwarf`, `lavabehemoth`,
`abyssdemon`, `elfraider`, `frostelf`, `frostlancer` e `giantant`. Em `home_locationmonster`, 35 linhas: os ursos em `ice_caverns` e `caverna_de_cristal`; os orcs
em `ancient_ruins` e `bosque_das_ruinas`, e os de fogo em `forja_vulcanica` e `campo_de_cinzas`; os anões em
`mina_abandonada` e `salao_das_estatuas`, e o da forja em `forja_vulcanica`; o behemoth nas duas fases de
fogo; o demônio em `catedral_profanada` e `terra_amaldicoada`; os elfos do gelo em
`ice_caverns` e `cidadela_celeste`, e o bárbaro em `bosque_das_ruinas` e `bosque_dos_cogumelos`; a formiga
em `oasis_das_dunas` e `bosque_dos_cogumelos`. Em `home_monsterloot`, o que cada um solta,
pelas regras da 043. Desfazer: `migrations/undo/045_undo.sql`.

**Migração 046** (Fortaleza dos Anões): só linhas novas. Em `home_location`, a fase
`fortaleza_dos_anoes`, nível 110; em `home_monster`, o chefe `dwarf_king`; em
`home_locationmonster`, os quatro anões, o behemoth de lava, o espírito de fogo e o chefe; em `home_monsterloot`, o que
cada um solta nesse nível, pelas regras da 030 e da 045. Desfazer: `migrations/undo/046_undo.sql`.

**Migração 047** (Acampamento Orc): só linhas novas. Em `home_location`, a fase `acampamento_orc`,
nível 28; em `home_monster`, o chefe `orc_chief`; em `home_locationmonster`, os cinco orcs, o lobo
sombrio e o chefe; em `home_monsterloot`, o que cada um solta nesse nível, pelas regras da 043 e da
045. Desfazer: `migrations/undo/047_undo.sql`.

**Migração 048** (monstros novos e nomes de chefes): em `home_monster`, 6 linhas novas (`bubbleslime`,
`bloodslime`, `knightslime`, `stonegolem`, `jackal` e `shadowjackal`), 90 monstros no total. Em
`home_locationmonster`, 14 linhas: o slime borbulhante em `porto_naufragado` e `poison_swamp`; o de sangue
em `forgotten_crypt`, `catedral_profanada` e `terra_amaldicoada`; o cavaleiro em `nave_da_catedral` e
`claustro_dos_monges`; o golem em `salao_das_estatuas`, `mina_abandonada` e `templo_em_ruinas`; o chacal em
`oasis_das_dunas`, e o das tumbas em `forgotten_crypt`, `templo_em_ruinas` e `terra_dos_mortos`. Em
`home_monsterloot`, o que cada um solta, pelas regras da 045. Três chefes do jogo mudam de nome e descrição,
com a mesma `game_key`: `ash_phoenix` (Titã de Fogo e Gelo), `spore_queen` (Ancião do Bosque) e
`storm_griffin` (Senhor da Tempestade); a descrição das fases deles acompanha. Desfazer: `migrations/undo/048_undo.sql`.

**Migração 049** (Templo Submerso): só linhas novas. Em `home_location`, a fase `templo_submerso`, nível 130; em
`home_monster`, o chefe `drowned_king` e os monstros `fishman`, `coralcrab`, `tidepriestess`, `hammerhead` e
`abyssshark` (95 no total); em `home_locationmonster`, os cinco, dois que já existiam (`bubbleslime` e `watersprite`)
e o chefe; em `home_monsterloot`, o que cada um solta nesse nível, pelas regras da 030,
da 043 e da 045. Desfazer: `migrations/undo/049_undo.sql`.

**Migração 050** (caça offline): coluna `stage_key` (anulável) em `home_idle_training`.
Desfazer: `migrations/undo/050_undo.sql`.

**Migração 051** (elementos): coluna `protecao_elementos` (anulável) em `home_item`, preenchida nos 134 itens
que têm `protecao`: os elementos na mesma ordem dos números ("fire,ice"). As 6 bugigangas passam a ter
`equipment_slot` = `trinket`, que estava vazio, e `home_equipment` ganha `trinket_id` (anulável).
Desfazer: `migrations/undo/051_undo.sql` (a bugiganga vestida volta para a mochila).

**Migração 052** (elemento das armas): preenche `dano_elemental` em `home_item`, que já existia e estava vazio,
nas 50 armas e munições que a planilha marca como elementais. Sem valor, o golpe é físico.
Desfazer: `migrations/undo/052_undo.sql`.

**Migração 053** (menos monstros por fase): cada fase fica com no máximo 6 tipos, do mesmo tema. Em
`home_locationmonster`, 63 linhas passam a `quantity = 0` (não vive mais ali; nada é apagado) e entram 2 novas em
`caverna_de_cristal` (`icefiresprite` e `icebushsniper`). A lista precisa ser a mesma de `world/stages/profiles/` no
jogo: o teste do banco compara as duas. Desfazer: `migrations/undo/053_undo.sql`.

**Migração 054** (banimento por IP): três colunas anuláveis em `home_customuser`: `last_address`, `ban_address`
e `ban_address_until`. Nenhuma linha muda. Desfazer: `migrations/undo/054_undo.sql`.

**Migração 055** (campos físicos e supremas): só 12 linhas novas em `home_spells`, 3 por vocação. `group` ganha o valor
`field`, e `effect_data.evolves_from` diz de qual ataque a suprema toma o lugar. Desfazer: `migrations/undo/055_undo.sql`.

**Migração 056** (suportes e supremas da segunda lista), só em `home_spells`: 30 linhas novas; as 12 linhas da 055 ganham
os nomes e os números da lista; as 15 magias antigas do jogo que não estão nas listas ficam com `status = false`, sem sair da tabela. Nenhuma
linha feita pelo site muda. Desfazer: `migrations/undo/056_undo.sql` (as linhas da 055 voltam no `migrate` seguinte).
- `vocation = 'All'`: a magia é de todas as vocações, e a chave começa com `shared_`.
- `group` ganha `passive` (sempre ativa; `effect_data.boons` diz o que dá) e `summon` (companheiro).
- `effect_data.title`: o nome que o jogo mostra, porque `name` não pode repetir na tabela.
- `effect_data.evolves_with`: o suporte que a suprema pede.

**Migração 057** (bestiário, VIP e troca de gemas): nenhuma tabela nova, porque o site já tinha quase tudo. Os abates vão para
`home_monsterkillcount`, os prêmios para `home_gold_ledger`, o VIP para `home_account.vip_time` e as gemas à venda para
`home_marketitem`. Entram só a coluna anulável `last_used_day` em `home_playerpotionusage` e a linha `gem` em `home_item`, com
`status = false` (não aparece em loja, monstro nem bolsa). Desfazer: `migrations/undo/057_undo.sql` (as gemas à venda voltam para o dono).

**Migração 058** (poções): uma linha nova em `home_item`, `potion_stamina`. As poções de mana, a forte de mana e o antídoto, que não
faziam nada no jogo, ficam com `status = false`, e quem as tinha na bolsa ou no mercado recebe poção de vida da mesma força.
As poções de vida saem dos monstros (`drop_chance = 0` em `home_monsterloot`; nenhuma linha é apagada) e só a
alquimista vende poções. Desfazer: `migrations/undo/058_undo.sql` (o que virou poção de vida na bolsa continua assim).

**Migração 059** (pontos de treino): coluna anulável `training_points` em `home_player`, os pontos ainda não gastos. O que
eles sobem já existia: `skill_attack` e `skill_defense` (10 para todos). Desfazer: `migrations/undo/059_undo.sql`.

**Migração 060** (missões com história): usa `home_quest`, `home_quest_rewards` e `home_npc`, que o site já tinha. Colunas anuláveis
em `home_quest` (`game_key`, `game_order`, `kind`, `target_key`, `target_amount`, `gold_reward`, `training_reward`) e em
`home_quest_rewards` (`quantity`); 26 capítulos, os itens deles e a moradora `Mestra Iara`, sem `game_key` porque só mercador tem.
O capítulo pago fica em `home_gold_ledger` com `reason = 'quest'`. Desfazer: `migrations/undo/060_undo.sql`.

**Migração 061** (recados de amigos): coluna anulável `unread` em `home_chatlog` e um índice só das não lidas. As amizades usam
`home_friendrelation` como estava. Desfazer: `migrations/undo/061_undo.sql`.

**Migração 062** (novidades): uma linha em `home_updatelog` com `update_type = 'game'`. Uma versão nova pede outra linha assim: a
primeira linha do texto é o título e as outras são o que mudou. Desfazer: `migrations/undo/062_undo.sql`.

O filtro de itens não precisou de migração: usa `home_ignoredloot` como o site deixou, e o ouro da venda entra em
`home_gold_ledger` com `reason = 'loot_sale'`.

## Como ler

- `coluna tipo`; `!` no fim do tipo = NOT NULL (obrigatória).
- `PK` = chave primária. `UNIQUE(...)` = não repete. `a -> tabela` = chave
  estrangeira: a coluna `a` aponta para o `id` (ou a PK) da outra tabela.
- **API:** módulo de `tibia-back-end/src/modules/` que lê ou grava a tabela.
  Sem API = só o site antigo (Django) usa.
- Tipos abreviados: `int` = integer, `bool` = boolean, `float8` = double
  precision, `timestamptz` = timestamp with time zone, `varchar` = character
  varying.

## Regras do Fabio para o banco

- Conteúdo do jogo (itens, vocações, magias, talentos, monstros...) vai nas
  tabelas `home_*`. Se faltar algo, crie ou altere uma tabela `home_*`,
  preferindo coluna ou tabela nova a mudar o que já existe.
- Toda tabela do jogo começa com `home_`. As antigas `game_*` saíram nas migrações 026 a 029;
  não crie outra.
- Antes de qualquer mudança no banco: backup (uma branch no Neon), mostrar ao
  Fabio exatamente o que muda e esperar o sim. A API aplica as migrações ao
  ser publicada.

## Mapa das ligações principais

```
home_customuser ─1:1─ home_account ─1:N─ home_player ──> home_vocation
                                          │  ├─> home_server, home_city (town_id)
                                          │  └─> home_location (current/destination)
                                          ├─1:1─ home_inventory ─1:N─ home_inventoryitem ──> home_item
                                          ├─1:1─ home_equipment ──> home_equipmentitem ──> home_item
                                          ├─1:N─ home_spellsplayer ──> home_spells
                                          ├─1:N─ home_player_talent ──> home_talent_node
                                          └─1:N─ home_gold_ledger, home_pvecombatlog ──> home_location (a fase)
home_city ─1:N─ home_location ─1:N─ home_locationmonster ──> home_monster ─1:N─ home_monsterloot ──> home_item
home_location ─1:N─ home_npc ─1:1─ home_npcitemssells / home_npcitemsbuys (itens em jsonb)
```

## Controle da API

### api_schema_migrations
Quais arquivos de `migrations/` já rodaram. API: `database/migrate.ts`.
- PK(name)
```
name text!, applied_at timestamptz!
```

## Contas e personagens (`home_*`)

### home_customuser
Usuário de login (e-mail e senha com hash do Django). As colunas `reset_*` guardam o único
código aberto de "Esqueci a senha" (só o hash; vazias quando não há; migração 026). `ban_until` e `ban_reason` são o banimento da conta. `last_address` é a rede de onde
ela jogou por último (só a última fica guardada); `ban_address` e `ban_address_until`, a rede fechada
junto com o banimento e até quando (migração 054). API: auth, bans.
- PK(id); UNIQUE(email)
```
id bigint!, password varchar(128)!, last_login timestamptz, is_superuser bool!, first_name varchar(150)!, last_name varchar(150)!, is_staff bool!, is_active bool!, date_joined timestamptz!, email varchar(254)!, ban_until timestamptz, ban_reason text, reset_code_id uuid, reset_code_hash char(64), reset_expires_at timestamptz, reset_attempts int, last_address varchar(45), ban_address varchar(45), ban_address_until timestamptz
```

### home_remembered_login
Aparelhos que ficam conectados ("Continuar conectado"), um por linha, até 5 por usuário (migração
041). `token_hash` é o sha256 do código que o aparelho guarda; o código em si nunca fica no banco.
`password_mark` é a marca da senha usada: trocar a senha encerra. `expires_at` é 30 dias depois do
último uso. API: auth.
- PK(id); UNIQUE(token_hash); user_id -> home_customuser (cascade)
```
id bigint!, user_id bigint!, token_hash char(64)!, password_mark varchar(16)!, created_at timestamptz! (padrão now()), last_used_at timestamptz! (padrão now()), expires_at timestamptz!
```

### home_account
Conta do jogo, uma por usuário (VIP, moedas, telefone). `coins` são as gemas do jogo, divididas
pelos personagens da conta (migração 026); só mudam junto com uma linha em `home_gold_ledger`. `account_type`: 1 = comum, 4 = GM (testa
o jogo com tudo aberto). `vip_time` é até quando a conta é VIP (vazio ou no passado = não é). API: auth, gems, players, vip.
- PK(id); UNIQUE(user_id); user_id -> home_customuser
```
id bigint!, vip_time timestamptz, lastday int!, account_type smallint!, coins int!, coins_transferable int!, tournament_coins int!, creation int!, recruiter int!, user_id bigint!, country_code varchar(5)!, phone_number varchar(15)!, state_code varchar(3)!, notify_on_player_attack bool!, notify_on_pve_end bool!, phone_verified_at timestamptz, verification_code varchar(6)!
```

### home_player
Personagem. A classificação (API ranking) lê `level`, `experience` e `vocation_id` daqui, sem tabela própria: ordena por nível, depois experiência, depois id, e divide em faixas de nível (1 a 9, 10 a 29, 30 a 49, 50 a 100, 101 a 200, 201 a 300, 301 a 400). Vida e mana (atuais e máximas) são por personagem; hoje a API cria
todos com 150 e 55 (`players/player.defaults.ts`). `movement_speed_to_travel`
é a velocidade de viagem do mapa do site, não a de andar no jogo. Muitas
colunas `*_minimized` e `tutorial_*` são só da tela do site. `balance` é o ouro
do personagem desde a migração 019; só muda junto com uma linha em
`home_gold_ledger`. `outfit_name` é o traje que o personagem veste (chave de
`home_outfit`; vazio = traje de aventureiro), desde a migração 022; antes
estava vazio para todos. `dust` é o pó de itens desmanchados, gasto na forja (vazio = 0, migração
034). `bank_gold` é o ouro guardado no banco (vazio = 0) e `bank_interest_day` o último dia de jogo
cujo rendimento já foi pago (migração 037). `stamina_amount` e `stamina_updated_at` são a stamina
do jogo: os pontos na última vez que mudaram e quando; o resto se conta pelo relógio
(`STAMINA_RULES`). O 2520 que o site grava vale como cheia. `stamina`, `staminamax` e
`stamina_last_change` são só do site. `skill_attack` e `skill_defense` sobem com os pontos de treino, e
`training_points` são os que ainda não foram gastos (migração 059). API: skills, stamina, players, market, stages, gold, bank, outfits, forge.
- PK(id); UNIQUE(name); account_id -> home_account; vocation_id -> home_vocation; server_id -> home_server; town_id -> home_city; current_location_id -> home_location; destination_id -> home_location; potion_to_heal_id -> home_item; potion_to_mana_id -> home_item
```
id bigint!, name varchar(255)!, level int!, health int!, healthmax int!, experience bigint!, lookprimary int!, looksecondary int!, lookhead int!, lookdetail int!, maglevel int!, mana int!, manamax int!, percentage_heal float8!, percentage_mana float8!, pos int!, conditions bytea!, sex int!, lastlogin bigint!, firstlogin bool!, lastip int!, skull smallint!, skulltime bigint!, lastlogout bigint!, onlinetime int!, balance bigint!, stamina_amount int!, stamina_updated_at timestamptz!, skill_attack int!, skill_defense int!, skill_fishing int!, xpboost_stamina int, xpboost_value int, task_points bigint!, boss_points int!, in_combat bool!, is_online bool!, travel_end_time timestamptz, movement_speed_to_travel int!, energy_to_travel int!, inventory_minimized bool!, travel_minimized bool!, monsters_minimized bool!, combatpvelog_minimized bool!, playerinfo_minimized bool!, equipment_minimized bool!, npc_minimized bool!, profile_minimized bool!, spells_minimized bool!, players_minimized bool!, account_id bigint!, current_location_id bigint, destination_id bigint, potion_to_heal_id bigint, potion_to_mana_id bigint, town_id bigint, server_id bigint, vocation_id bigint, lookaddon1 bool!, lookaddon2 bool!, outfit_name varchar(255)!, mount_name varchar(255)!, chat_minimized bool!, atualizacoes_minimized bool!, combatpvplog_minimized bool!, toppvp_minimized bool!, last_death_at timestamptz, map_minimized bool!, tutorial_001 bool!, tutorial_002 bool!, tutorial_003 bool!, tutorial_004 bool!, energy_to_travel_reduction int!, movement_speed_to_travel_reduction int!, monstersdead_minimized bool!, auto_organize bool!, hide_empty_slots bool!, globalcombatpvelog_minimized bool!, pvp_mode bool!, allow_game_sound bool!, topbestiary_minimized bool!, friends_minimized bool!, monsterskilled_minimized bool!, stamina int!, stamina_last_change int!, staminamax int!, travel_start_time timestamptz, npc_company timestamptz, dust bigint, bank_gold bigint, bank_interest_day date, training_points int
```

### home_vocation
As 4 vocações (knight, paladin, sorcerer, druid; ids 1 a 4). `description`
guarda o título ("Knight"). API: players, vocations.
- PK(id)
```
id bigint!, name varchar(50)!, description text!, start_health float8, start_mana float8, mana_regeneration float8, movement_speed float8, defense float8, selection_text text
```

### home_talent_tree / home_talent_node
A árvore de talentos (migração 009): o tamanho da grade e cada talento, com o bônus em `bonus`.
Os que cada personagem comprou ficam em `home_player_talent`. API: content, game-state.
- tree: PK(game_key)
- node: PK(game_key); tree_key -> home_talent_tree; parent_key -> home_talent_node
```
home_talent_tree: game_key varchar(32)!, columns smallint!, rows smallint!, points_per_levels smallint!
home_talent_node: game_key varchar(64)!, tree_key varchar(32)!, game_order int!, title varchar(80)!, description varchar(200)!, col smallint!, row smallint!, parent_key varchar(64), level smallint!, cost smallint!, branch varchar(16)!, bonus jsonb!
```

### home_server
Mundos do jogo. API: world.
- PK(id); UNIQUE(name)
```
id bigint!, name varchar(100)!, creation_date timestamptz!, status varchar(50)!, energy_to_revive int!, record_players_online int!, date_record_players_online timestamptz
```

## Conteúdo do jogo (`home_*`)

### home_content_version
Uma linha (id 1) com a versão do conteúdo; o jogo baixa `/content` quando ela
muda. API: content.
- PK(id)
```
id smallint!, version int!, updated_at timestamptz!
```

### home_item
Itens (330 do jogo têm `game_key`, desde a migração 025: os 319 da planilha do Fabio, que
trocaram os 105 itens antigos, mais as 8 poções e ferramentas e as 6 chaves dos baús, `item_type = 'key'`, migrações 037 e 039). As colunas `game_key` até
`max_durability` vieram da migração 008 e `dust` da 025; as outras são do site. A planilha
usa `imbuing_slots` (espaços de encanto), `protecao` (texto da proteção, como "5 %"), `protecao_elementos` (o elemento de cada número),
`alcance`, `bonus` e `equipment_movement_speed_to_travel` (velocidade). API: content,
inventory, market.
- PK(id)
```
id bigint!, name varchar(100)!, item_type varchar(50)!, friendly_type_name varchar(50)!, description text, image text, level_to_use int!, level_to_do int!, price_to_sell int!, price_to_buy int!, tier_class int, imbuing_slots int, bonus text, protecao text, protecao_elementos text, dropa_de text, mod_na_defesa text, dano_elemental text, duracao_em_minutos text, peso_em_oz numeric(10,2), soul_points text, cargas text, regeneracao_em_segs text, mana_p_fazer text, dano_medio text, spell_words text, alcance text, bonus_de_skill text, localizacao text, mana_por_ataque text, magic_level_p_usar text, tipo text, premium text, efeito text, percentage_hit text, atributos text, equipment_attack int, equipment_defense int, equipment_magic int, equipment_weapon_onehand bool!, equipment_vocation text, equipment_slots int, potion_effect_duration int, potion_heal_amount_paladin int, potion_heal_amount_paladin_premmy int, potion_attack_amount int, potion_defense_amount int, potion_magic_amount int, potion_heal_amount_knight int, potion_heal_amount_knight_premmy int, stackable bool!, food_heal_amount_knight int, food_heal_amount_knight_premmy int, food_heal_amount_paladin int, food_heal_amount_paladin_premmy int, food_heal_amount_sorcerer_druid int, food_heal_amount_sorcerer_druid_premmy int, food_mana_amount_knight int, food_mana_amount_knight_premmy int, food_mana_amount_paladin int, food_mana_amount_paladin_premmy int, food_mana_amount_sorcerer_druid int, food_mana_amount_sorcerer_druid_premmy int, potion_heal_amount_sorcerer_druid int, potion_heal_amount_sorcerer_druid_premmy int, potion_mana_amount_knight int, potion_mana_amount_knight_premmy int, potion_mana_amount_paladin int, potion_mana_amount_paladin_premmy int, potion_mana_amount_sorcerer_druid int, potion_mana_amount_sorcerer_druid_premmy int, equipment_movement_speed_to_travel int, potion_movement_speed_to_travel_amount int, updated_at timestamptz!, status bool!, game_key varchar(64), game_order int, rarity varchar(20), equipment_slot varchar(20), equipment_armor int, max_stack int, max_durability int, dust int
```

### home_spells
Magias. Guarda também as magias do jogo (linhas com `game_key`, migrações 009, 024, 055 e 056). `group`, `effect` e `vocation` são texto livre. API: content, game-state.
- PK(id); UNIQUE(name)
```
id bigint!, name varchar(255)!, image text, spell_words text, prem bool!, mana int!, level int!, price int!, group text, effect text, vocation text, status bool!, item_name text, conjure_amount int, bonus_equipment_attack int!, bonus_equipment_defense int!, bonus_equipment_magic int!, bonus_equipment_movement_speed_to_travel int!, bonus_equipment_slots int!, bonus_food_heal_amount int!, bonus_food_mana_amount int!, bonus_potion_attack_amount int!, bonus_potion_defense_amount int!, bonus_potion_effect_duration int!, bonus_potion_heal_amount int!, bonus_potion_magic_amount int!, bonus_potion_mana_amount int!, bonus_potion_movement_speed_to_travel_amount int!, heal_max int!, heal_min int!, game_key varchar(64), cooldown float8, damage float8, effect_data jsonb, damage_min float8, damage_max float8, power_ups text
```

### home_spellsplayer
Magias que cada personagem aprendeu, além das que a vocação já traz (`status` = aprendida).
API: game-state.
- PK(id); player_id -> home_player; spell_id -> home_spells
```
id bigint!, status bool!, player_id bigint!, spell_id bigint!
```

### home_npc
Moradores (os 4 mercadores do jogo têm `game_key`; a Mestra Iara, das missões, não). API: content, quests.
- PK(id); location_id -> home_location
```
id bigint!, name varchar(100)!, npc_type varchar(50)!, location_id bigint, status bool!, game_key varchar(64)
```

### home_npcitemssells
O que cada morador vende (lista de itens em jsonb). API: content.
- PK(id); UNIQUE(npc_id); npc_id -> home_npc
```
id bigint!, npc_id bigint!, itens jsonb
```

### home_npcitemsbuys
O que cada morador compra (jsonb). Sem API: é só do site.
- PK(id); UNIQUE(npc_id); npc_id -> home_npc
```
id bigint!, npc_id bigint!, itens jsonb
```

### home_monster
Monstros. Os do jogo têm `game_key` (o `id` de `enemy_roster.json` ou o `enemy_id` do chefe);
`race` é a família, ou `boss` nos chefes de fase (migração 027). O jogo ainda usa os números dos
arquivos dele; aqui é a cópia. API: stages, inventory (sorteio da caçada).
- PK(id)
```
id bigint!, name varchar(100)!, health int!, attack int, defense int, energy int, combat_time interval, experience_reward bigint, image text, race varchar(100), behaviour text, description text, immune text, loot_list text, strong text, weakness text, gold int, fixed_locations text, status bool!, game_key varchar(64)
```

### home_monsterloot
O que cada monstro deixa cair. Nos do jogo (migração 030), `drop_chance` é um peso: quanto o
item sai em relação aos outros da mesma lista. O nível da fase decide quais itens da lista
podem cair nela (`LOOT_RULES` em `loot-odds.ts`), menos nas linhas com `any_level`
verdadeiro, que são prêmios raros e caem em qualquer nível (migração 033); as colunas de bônus são do site e
ficam em 0. API: inventory (sorteio da caçada).
- PK(id); UNIQUE(item_id, monster_id); item_id -> home_item; monster_id -> home_monster
```
id bigint!, drop_chance float8!, drop_min int!, drop_max int!, item_id bigint!, monster_id bigint!, max_bonus_attack int!, max_bonus_defense int!, max_bonus_food_heal_amount int!, max_bonus_food_mana_amount int!, max_bonus_magic int!, max_bonus_potion_attack_amount int!, max_bonus_potion_defense_amount int!, max_bonus_potion_effect_duration int!, max_bonus_potion_heal_amount int!, max_bonus_potion_mana_amount int!, max_bonus_movement_speed_to_travel int!, max_bonus_slot int!, bonus_attack_chance float8!, bonus_defense_chance float8!, bonus_food_heal_amount_chance float8!, bonus_food_mana_amount_chance float8!, bonus_magic_chance float8!, bonus_potion_attack_amount_chance float8!, bonus_potion_defense_amount_chance float8!, bonus_potion_effect_duration_chance float8!, bonus_potion_heal_amount_chance float8!, bonus_potion_mana_amount_chance float8!, bonus_movement_speed_to_travel_chance float8!, bonus_slot_chance float8!, bonus_potion_magic_amount_chance float8!, bonus_potion_movement_speed_to_travel_amount_chance float8!, max_bonus_potion_magic_amount int!, max_bonus_potion_movement_speed_to_travel_amount int!, any_level bool
```

### home_city
Cidades do mapa do site. A linha `Shadown` é a cidade do jogo, dona das fases (migração 027). Sem API.
- PK(id)
```
id bigint!, name varchar(100)!, description text!, posx int!, posy int!, posx_map int!, posy_map int!
```

### home_location
Lugares dentro de uma cidade. As fases do jogo são as linhas com `game_key` (a chave da fase):
`name` = título, `level_requirement` = nível mínimo, `pos` = ordem no portal, `status` = aberta
(migração 027). API: stages, inventory.
- PK(id); city_id -> home_city
```
id bigint!, name varchar(100)!, description text!, level_requirement int!, pos int!, city_id bigint!, image text, pvp bool!, temple bool!, game_key varchar(64), status bool! (padrão true)
```

### home_locationmonster
Quais monstros aparecem em cada lugar. Toda fase precisa de um com `race = 'boss'`.
`quantity` é o quanto o monstro é comum no sorteio dos itens; 0 = não solta nada ali.
API: stages, inventory.
- PK(id); location_id -> home_location; monster_id -> home_monster
```
id bigint!, quantity int!, location_id bigint!, monster_id bigint!
```

### home_quest
Missões dadas por um morador. As do jogo têm `game_key` e seguem `game_order`: uma de cada vez. `kind` diz o que pedem: `kills`
(derrotar `target_amount` do monstro `target_key`), `clear` (vencer a fase `target_key` tantas vezes) ou `danger` (vencê-la nesse
nível de perigo). API: quests.
- PK(id); npc_id -> home_npc
```
id bigint!, name varchar(100)!, description text!, required_level int!, experience_reward bigint!, npc_id bigint!, game_key varchar(64), game_order int, kind varchar(16), target_key varchar(64), target_amount int, gold_reward int, training_reward int
```

### home_quest_rewards
Itens de recompensa de cada missão, com a quantidade (vazio = 1). API: quests.
- PK(id); UNIQUE(item_id, quest_id); item_id -> home_item; quest_id -> home_quest
```
id int!, quest_id bigint!, item_id bigint!, quantity int
```

### home_forgerecipe
Receitas de forja de um morador (reagentes em jsonb, item de resultado). Sem API.
- PK(id); npc_id -> home_npc; result_item_id -> home_item
```
id bigint!, reagents jsonb!, npc_id bigint!, result_item_id bigint!, bonus_attack_chance float8, bonus_defense_chance float8, bonus_food_heal_amount_chance float8, bonus_food_mana_amount_chance float8, bonus_magic_chance float8, bonus_movement_speed_to_travel_chance float8, bonus_potion_attack_amount_chance float8, bonus_potion_defense_amount_chance float8, bonus_potion_effect_duration_chance float8, bonus_potion_heal_amount_chance float8, bonus_potion_magic_amount_chance float8, bonus_potion_mana_amount_chance float8, bonus_potion_movement_speed_to_travel_amount_chance float8, bonus_slot_chance float8, max_bonus_attack int, max_bonus_defense int, max_bonus_food_heal_amount int, max_bonus_food_mana_amount int, max_bonus_magic int, max_bonus_movement_speed_to_travel int, max_bonus_potion_attack_amount int, max_bonus_potion_defense_amount int, max_bonus_potion_effect_duration int, max_bonus_potion_heal_amount int, max_bonus_potion_magic_amount int, max_bonus_potion_mana_amount int, max_bonus_potion_movement_speed_to_travel_amount int, max_bonus_slot int, quantity int!, min_bonus_attack int, min_bonus_defense int, min_bonus_food_heal_amount int, min_bonus_food_mana_amount int, min_bonus_magic int, min_bonus_movement_speed_to_travel int, min_bonus_potion_attack_amount int, min_bonus_potion_defense_amount int, min_bonus_potion_effect_duration int, min_bonus_potion_heal_amount int, min_bonus_potion_magic_amount int, min_bonus_potion_mana_amount int, min_bonus_potion_movement_speed_to_travel_amount int, min_bonus_slot int, status bool!, name varchar(100)
```

### home_bestiary
Tarefas de bestiário (matar N monstros para um morador). Sem API.
- PK(id); monster_id -> home_monster; monster_daily_id -> home_monster; npc_id -> home_npc
```
id bigint!, name varchar(255)!, description text!, required_quantity int!, experience_reward bigint!, monster_id bigint, npc_id bigint!, type text!, daily_last_date timestamptz, monster_daily_id bigint
```

### home_bestiary_monster_daily_to_change
Monstros que podem virar a tarefa diária de um bestiário. Sem API.
- PK(id); UNIQUE(bestiary_id, monster_id); bestiary_id -> home_bestiary; monster_id -> home_monster
```
id int!, bestiary_id bigint!, monster_id bigint!
```

### home_bestiaryreward
Itens de recompensa de um bestiário, com chances de bônus. Sem API.
- PK(id); bestiary_id -> home_bestiary; item_id -> home_item
```
id bigint!, quantity int!, bonus_attack_chance float8, bonus_defense_chance float8, bonus_magic_chance float8, bonus_movement_speed_to_travel_chance float8, bonus_slot_chance float8, bonus_potion_effect_duration_chance float8, bonus_potion_heal_amount_chance float8, bonus_potion_mana_amount_chance float8, bonus_potion_attack_amount_chance float8, bonus_potion_defense_amount_chance float8, bonus_potion_magic_amount_chance float8, bonus_potion_movement_speed_to_travel_amount_chance float8, bonus_food_heal_amount_chance float8, bonus_food_mana_amount_chance float8, max_bonus_attack int, max_bonus_defense int, max_bonus_magic int, max_bonus_movement_speed_to_travel int, max_bonus_slot int, max_bonus_potion_effect_duration int, max_bonus_potion_heal_amount int, max_bonus_potion_mana_amount int, max_bonus_potion_attack_amount int, max_bonus_potion_defense_amount int, max_bonus_potion_magic_amount int, max_bonus_potion_movement_speed_to_travel_amount int, max_bonus_food_heal_amount int, max_bonus_food_mana_amount int, bestiary_id bigint!, item_id bigint!, min_bonus_attack int, min_bonus_defense int, min_bonus_food_heal_amount int, min_bonus_food_mana_amount int, min_bonus_magic int, min_bonus_movement_speed_to_travel int, min_bonus_potion_attack_amount int, min_bonus_potion_defense_amount int, min_bonus_potion_effect_duration int, min_bonus_potion_heal_amount int, min_bonus_potion_magic_amount int, min_bonus_potion_mana_amount int, min_bonus_potion_movement_speed_to_travel_amount int, min_bonus_slot int
```

## Itens do personagem (`home_*`)

### home_inventory
Mochila, uma por personagem. API: players, player-items (`/players/:id/items`).
- PK(id); UNIQUE(player_id); player_id -> home_player
```
id bigint!, slots int!, player_id bigint!
```

### home_inventoryitem
Cada item na mochila, com os bônus que ganhou. Desde a migração 021 é a mochila
que o jogo mostra: `inventory_slot` é a posição (0 a 19), e a API (player-items,
gold, market, enchantments, stages) muda estas linhas a cada compra, venda, troca,
uso ou espólio. `rarity` (migração 038; vazio = comum) é a raridade desta peça, sorteada quando
ela cai (QUALITY_RULES em `item-quality.ts`); o que a peça ganhou a mais fica em
`bonus_equipment_attack` e `bonus_equipment_defense` (defesa ou armadura, a que o item tiver).
O jogo grava 0 nos outros `bonus_*`. API: player-items.
- PK(id); inventory_id -> home_inventory; item_id -> home_item
```
id bigint!, quantity bigint!, inventory_slot int!, bonus_equipment_attack int!, bonus_equipment_defense int!, bonus_equipment_magic int!, bonus_equipment_slots int!, inventory_id bigint!, item_id bigint!, bonus_food_heal_amount int!, bonus_food_mana_amount int!, bonus_potion_attack_amount int!, bonus_potion_defense_amount int!, bonus_potion_effect_duration int!, bonus_potion_heal_amount int!, bonus_potion_mana_amount int!, bonus_equipment_movement_speed_to_travel int!, bonus_potion_magic_amount int!, bonus_potion_movement_speed_to_travel_amount int!, rarity varchar(16)
```

### home_equipment
O que o personagem veste, um campo por espaço do corpo. Espaços do jogo: weapon ->
weapon_id, body -> armor_id, legs -> leg_id, boots -> boots_id, head -> helmet_id,
shield -> shield_id, ring -> ring_id, amulet -> amulet_id, backpack -> backpack_id,
ammo -> ammo_id, trinket -> trinket_id (migração 051). As chaves estrangeiras são `DEFERRABLE INITIALLY DEFERRED`. API:
players, player-items.
- PK(id); UNIQUE(player_id); player_id -> home_player; ammo_id, amulet_id, armor_id, backpack_id, boots_id, helmet_id, leg_id, ring_id, shield_id, trinket_id, weapon_id -> home_equipmentitem
```
id bigint!, ammo_id bigint, amulet_id bigint, armor_id bigint, backpack_id bigint, boots_id bigint, helmet_id bigint, leg_id bigint, ring_id bigint, shield_id bigint, weapon_id bigint, player_id bigint!, trinket_id bigint
```

### home_equipmentitem
Um item vestido, com a raridade e os bônus da peça, como em `home_inventoryitem`. `slot` é o espaço do jogo (weapon, body,
legs...); na munição, `quantity` é quantas flechas. API: player-items.
- PK(id); equipment_id -> home_equipment; item_id -> home_item
```
id bigint!, equipment_id bigint, bonus_equipment_attack int!, bonus_equipment_defense int!, bonus_equipment_magic int!, bonus_equipment_slots int!, bonus_potion_effect_duration int!, bonus_potion_heal_amount int!, bonus_potion_mana_amount int!, bonus_potion_attack_amount int!, bonus_potion_defense_amount int!, bonus_equipment_movement_speed_to_travel int!, bonus_food_heal_amount int!, bonus_food_mana_amount int!, slot varchar(50)!, item_id bigint!, quantity bigint!, bonus_potion_magic_amount int!, bonus_potion_movement_speed_to_travel_amount int!, rarity varchar(16)
```

### home_favoriteequipmentitem / home_favoriteinventoryitem
Itens marcados como favoritos. No jogo é o item travado: não dá para largar, desmanchar, vender nem
gastar. A API apaga e refaz a marca junto com a linha do item. API: player-items.
- favoriteequipmentitem: PK(id); UNIQUE(equipment_slot_id, player_id); equipment_slot_id -> home_equipmentitem; player_id -> home_player
- favoriteinventoryitem: PK(id); UNIQUE(inventory_slot_id, player_id); inventory_slot_id -> home_inventoryitem; player_id -> home_player
```
home_favoriteequipmentitem: id bigint!, favorited_at timestamptz!, equipment_slot_id bigint!, player_id bigint!
home_favoriteinventoryitem: id bigint!, favorited_at timestamptz!, inventory_slot_id bigint!, player_id bigint!
```

### home_boxrewarditem
Itens de recompensa guardados numa caixa do personagem. Sem API.
- PK(id); item_id -> home_item; player_id -> home_player
```
id bigint!, quantity int!, created_at timestamptz!, item_id bigint, player_id bigint!, bonus_equipment_attack int!, bonus_equipment_defense int!, bonus_equipment_magic int!, bonus_equipment_movement_speed_to_travel int!, bonus_equipment_slots int!, bonus_food_heal_amount int!, bonus_food_mana_amount int!, bonus_potion_attack_amount int!, bonus_potion_defense_amount int!, bonus_potion_effect_duration int!, bonus_potion_heal_amount int!, bonus_potion_magic_amount int!, bonus_potion_mana_amount int!, bonus_potion_movement_speed_to_travel_amount int!
```

### home_ignoredloot
Itens que o personagem não quer carregar: saem da caçada já vendidos, pelo preço do mercador. API: loot-filter.
- PK(id); UNIQUE(item_id, player_id); item_id -> home_item; player_id -> home_player
```
id bigint!, item_id bigint!, player_id bigint!
```

### home_playerpotionusage
Quantas poções de cada tipo o personagem usou e o último dia de jogo em que usou (`last_used_day`, migração 057). O jogo
só conta aqui a de stamina, que é uma por dia. API: stamina.
- PK(id); item_id -> home_item; player_id -> home_player
```
id bigint!, total_used bigint!, item_id bigint!, player_id bigint!, last_used_day date
```

### home_itemdestroylog
Registro de itens destruídos: os largados e os desmanchados em pó. API: player-items, forge.
- PK(id); player_id -> home_player
```
id bigint!, item_name varchar(100)!, quantity bigint!, destroyed_at timestamptz!, player_id bigint!
```

## Mercado e lojas (`home_*`)

### home_marketitem
Ofertas do mercado entre jogadores. API: market (lista as ofertas, põe à venda, compra e retira). O preço vale para a oferta inteira, na moeda de `currency` (`gold` ou `gems`, escolhida por quem vende; migração 019); a peça vai e volta com a raridade e os bônus dela, como em `home_inventoryitem`. Uma oferta fica à venda por 7 dias; depois só o vendedor a vê, para retirar. As linhas do item `gem` são gemas à venda por ouro (`quantity` gemas, sem prazo): só o módulo gem-exchange as lê.
- PK(id); item_id -> home_item; seller_id -> home_player
```
id bigint!, quantity bigint!, price bigint!, currency varchar(8)! (padrão 'gems'), stackable bool!, created_at timestamptz!, item_id bigint!, seller_id bigint!, bonus_equipment_attack int!, bonus_equipment_defense int!, bonus_equipment_magic int!, bonus_equipment_slots int!, bonus_food_heal_amount int!, bonus_food_mana_amount int!, bonus_potion_attack_amount int!, bonus_potion_defense_amount int!, bonus_potion_effect_duration int!, bonus_potion_heal_amount int!, bonus_potion_mana_amount int!, bonus_equipment_movement_speed_to_travel int!, bonus_potion_magic_amount int!, bonus_potion_movement_speed_to_travel_amount int!, rarity varchar(16)
```

### home_markettransactionlog
Vendas feitas no mercado. API: market grava uma linha por compra, com a moeda em `currency`.
- PK(id); buyer_id -> home_player; item_id -> home_item; seller_id -> home_player
```
id bigint!, quantity bigint!, price bigint!, currency varchar(8)! (padrão 'gems'), date timestamptz!, item_id bigint!, buyer_id bigint!, seller_id bigint!
```

### home_npctransactionlog
Compras e vendas com moradores. Sem API.
- PK(id); item_id -> home_item; npc_id -> home_npc
```
id bigint!, transaction_type varchar(10)!, amount int!, timestamp timestamptz!, item_id bigint!, npc_id bigint!
```

### home_transaction
Pagamentos de VIP e produtos. A API grava só os Pix de gemas (`gem-shop`): `product` = `gems:<pacote>`, `status` = `pending`, `paid`, `expired`, `refunded` ou `failed`, `payment_id` = ordem no Mercado Pago, `extra_data.gems` = gemas do pacote.
- PK(id); player_id -> home_player
```
id bigint!, product varchar(255)!, status varchar(20)!, amount numeric(10,2)!, transaction_date timestamptz!, payment_date timestamptz, qrcode text, payment_code text, payment_id text, vip_days int!, player_id bigint!, email_sent bool!, extra_data jsonb, vocation_applied bool!
```

## Tarefas diárias e criatura do dia (`home_*`)

### home_daily_task
As tarefas que a API pode sortear. Migração 012. API: daily-tasks.
- PK(game_key); kind em ('kills', 'clears', 'runs')
```
game_key varchar(32)!, game_order smallint!, title varchar(80)!, description text!, kind varchar(16)!, target int!, min_level int!, reward_gems int!, active boolean!
```

### home_daily_task_progress
As 3 tarefas de cada personagem no dia (dia de Brasília) e quanto já fez.
Migração 012. API: daily-tasks.
- PK(player_id, day, task_key); player_id -> home_player (cascade); task_key -> home_daily_task
```
player_id bigint!, day date!, task_key varchar(32)!, slot smallint!, progress int!, claimed_at timestamptz, updated_at timestamptz!
```

### home_daily_creature
As famílias de monstros que podem ser a criatura do dia (`family` é a do
`enemy_roster.json` do jogo). Migração 013. API: daily-creature.
- PK(family)
```
family varchar(32)!, game_order smallint!, name varchar(60)!, description text!, experience_multiplier numeric(4,2)!, active boolean!
```

### home_idle_training
O que cada personagem faz offline: `stage_key` vazio é treino (6 de experiência
por hora, até 12 horas), preenchido é caça na fase com esse `game_key` (experiência
e ouro conforme o nível dela e itens, até 8 horas). Nada antes de 10 minutos.
Uma linha por personagem, então ninguém treina e caça junto; enquanto ela existe,
ele some da cidade e não entra em fases. Migrações 016 e 050. API: idle-training.
- PK(player_id); player_id -> home_player (cascade)
```
player_id bigint!, started_at timestamptz! (padrão now()), stage_key varchar(64)
```

### home_forge_upgrade
Até onde cada personagem forjou cada item, pela chave do item no jogo. Cada nível
dá 10% do ataque, defesa e armadura do item (no mínimo 1). Custos e chances ficam
na API (FORGE_RULES). `rarities_gained` não é mais lida desde a migração 038, que passou as
raridades ganhas para as peças; ficou para o desfazer. Migrações 017 e 036. API: forge.
- PK(player_id, item_key); player_id -> home_player (cascade); CHECK tier entre 0 e 10, rarities_gained entre 0 e 4
```
player_id bigint!, item_key varchar(64)!, tier smallint! (padrão 0), rarities_gained smallint, updated_at timestamptz! (padrão now())
```

### home_equipmentwear
Usos que restam de cada item gasto do personagem, pela chave do item no jogo (como a forja,
vale para o tipo do item). Sem linha, o item está inteiro: o máximo é
`home_item.max_durability`. Cada caçada terminada e cada invasão em que o personagem lutou
gasta 1 uso do que ele veste; em 0 o item não serve até o conserto, que apaga a linha. O preço
fica na API (WEAR_RULES) e o ouro sai com `reason` `repair`. Migração 035. API: wear.
- PK(player_id, item_key); player_id -> home_player (cascade); CHECK uses_left >= 0
```
player_id bigint!, item_key varchar(64)!, uses_left int!, updated_at timestamptz! (padrão now())
```

### home_gold_ledger
Histórico do ouro e das gemas de cada personagem: cada ganho ou gasto, com o saldo depois.
`currency` diz a moeda (`gold`, `gems`, `dust` ou `bank`, migrações 026, 034 e 037; o pó tem `reason` `dismantle`, `forge`,
`chest` ou `roulette`; o ouro guardado no banco tem `deposit`, `withdraw` ou `interest`, este com `ref` = o dia). O saldo atual fica em
`home_player.balance` (ouro, por personagem) e `home_account.coins` (gemas, por conta; nas
linhas de antes da 026 o `balance_after` das gemas é o saldo só daquele personagem). `reason` do ouro: `from_save`, `stage_run`, `daily`,
`bank_deposit`, `bank_withdraw`, `chest` (baú aberto), `roulette` (giro pago, `ref` = `<dia>#<número do giro>`, que conta os giros do dia), `roulette_prize` (ouro ganho na roleta), `npc_buy`, `npc_sale`, `npc_refund`, `market_buy`, `market_sale`, `market_refund`, `forge`,
`forge_refund`, `enchantment`, `enchantment_refund`, `starter` (300 para cada
personagem novo, `ref = 'new-character'`), `duel` (20 de ouro para quem vence um duelo ranqueado,
`ref = 'duel:<id em home_pvpcombatlog>'`), `raid` (prêmio da invasão da cidade,
`ref = 'raid:<evento>:<início>'`, uma vez por invasão), `daily_boss` (chefe do dia, `ref` = o dia), `bestiary` (`ref = '<monstro>:<abates>'`), `exchange_buy` e `exchange_sale`
(troca de gemas por ouro, `ref` = a oferta). Um `ref` repetido para o mesmo motivo não
paga duas vezes. Migração 019. API: gold, gems.

`reason` das gemas: site_coins (moedas que a conta já tinha no site), welcome (uma vez por conta), revive, daily_task, stage_clear, first_clear e daily_boss (só linhas antigas: as fases não pagam mais gemas), forge (tentativa de forja), forge_refund (gemas de uma forja que não salvou) enchantment (encantamento da maga), guild_create (fundar guilda), guild_refund (gemas de uma guilda que não foi criada), market_buy (compra no mercado, `ref` = a oferta), market_refund (compra que outro jogador fez antes) market_sale (pagamento ao vendedor, já sem a taxa de 5%) raid (3 gemas para quem ajudou a vencer a invasão da cidade, uma vez por invasão) e outfit (compra de um traje, `ref` = `outfit:<traje>`, então cada traje se paga uma vez) e roulette (gemas ganhas na roleta), vip (dias de VIP), exchange_offer (gemas postas à venda), exchange_back (oferta retirada) e exchange_buy (gemas compradas de outro jogador).

- PK(id); player_id -> home_player (cascade); UNIQUE(player_id, currency, reason, ref) quando `ref` não é nulo
```
id bigint!, player_id bigint!, amount bigint!, reason varchar(32)!, ref varchar(96), balance_after bigint!, created_at timestamptz! (padrão now()), currency varchar(8)! (padrão 'gold')
```

### home_outfit
Catálogo de trajes (migração 022). Só mudam a aparência no jogo, sem bônus.
Os que têm uma pasta com a sua chave em `entities/player/outfits/` trocam o desenho
inteiro; os outros tingem a roupa. `vocation` (migração 044, em minúsculas) diz a única
vocação que vê, compra e veste o traje; vazio = todas.
`tint` é a cor (#rrggbb) e `strength` o quanto a roupa pega essa cor (0 deixa como
está). `aventureiro` é grátis e de todos. Os outros custam gemas
(`home_gold_ledger` em gemas, `reason = 'outfit'`). API: outfits.
- PK(game_key)
```
game_key varchar(32)!, title varchar(64)!, price_gems int! (padrão 0), tint varchar(9)! (padrão '#ffffff'), strength real! (padrão 0), game_order int! (padrão 0), status bool! (padrão true), vocation varchar(16)
```

### home_player_talent
Os talentos de cada personagem, na ordem em que pegou (migração 028). A API confere a
árvore, o nível e os pontos sempre que lê ou grava. API: game-state.
- PK(player_id, talent_key); player_id -> home_player (cascade); talent_key -> home_talent_node
```
player_id bigint!, talent_key varchar(64)!, game_order smallint!, created_at timestamptz! (padrão now())
```

### home_player_outfit
Trajes que cada personagem comprou (migração 022). O traje vestido fica em
`home_player.outfit_name`. API: outfits.
- PK(player_id, outfit_key); player_id -> home_player (cascade); outfit_key -> home_outfit
```
player_id bigint!, outfit_key varchar(32)!, created_at timestamptz! (padrão now())
```

### home_loyalty_day
Dias em que a conta jogou, no horário de Brasília (migração 023): entrou na cidade
online ou terminou uma fase. A migração copiou uma vez os dias com fase terminada
nas partidas. A soma dos dias dá o nível de fidelidade, com as regras na API
(LOYALTY_RULES): um nível a cada 7 dias, até o 10, com +1% de experiência nas fases
por nível. API: loyalty.
- PK(account_id, day); account_id -> home_account (cascade)
```
account_id bigint!, day date!
```

### home_enchantment
Quantos usos restam de cada encantamento de cada personagem (`uses_left`, migração 035) e em
qual item está (`item_key`, migração 020). `expires_at` é de quando duravam horas e ninguém
mais lê. Os tipos, custos e bônus ficam na API
(ENCHANTMENT_RULES, em `enchantment-rules.ts`). Na arma: `lamina_ardente`, `furia_elemental`,
`mente_veloz` e `golpe_amplo`. Na armadura: `pele_de_pedra`, `sangue_forte`, `couraca_runica`,
`bencao_vital` e `passo_leve`. O bônus só vale enquanto o item está
vestido e inteiro. 40 usos cada; ao zerar, a linha é apagada. Migração 018. API: enchantments.
- PK(player_id, kind); player_id -> home_player (cascade)
```
player_id bigint!, kind varchar(32)!, expires_at timestamptz!, item_key varchar(64), uses_left int
```

## Combate e viagem do site (`home_*`, sem API)

### home_activepvecombat
Caça em andamento de um personagem. As do jogo têm `run_id` (o código da partida) e apontam
para o chefe da fase em `location_monster_id`; uma por personagem (migração 027). API: stages.
- PK(id); location_monster_id -> home_locationmonster; monster_id -> home_monster; player_id -> home_player
```
id bigint!, start_time timestamptz!, end_time timestamptz!, monster_id bigint!, player_id bigint!, location_monster_id bigint, actual_end_time timestamptz!, time_combat int!, run_id uuid, danger smallint
```

### home_activegrouppvecombat
Caça em andamento de um grupo.
- PK(id); location_monster_id -> home_locationmonster; monster_id -> home_monster; group_id -> home_group
```
id bigint!, monster_quantity int!, start_time timestamptz!, end_time timestamptz!, group_id bigint!, location_monster_id bigint, monster_id bigint!, actual_end_time timestamptz, actual_monster_quantity int!
```

### home_activepvpcombat
Luta entre jogadores em andamento.
- PK(id); attacker_id -> home_player; defender_id -> home_player
```
id bigint!, start_time timestamptz!, end_time timestamptz!, attacker_id bigint!, defender_id bigint!
```

### home_pvecombatlog / home_pvecombatgloballog
Resultado de cada caça (do personagem / geral). As partidas do jogo são as linhas de
`home_pvecombatlog` com `location_id` (a fase): `status_combat` é `victory` ou `defeat`,
`time_combat` os segundos, `monsters_killed` as mortes e `danger` o nível de perigo (vazio nas
antigas). Recordes, ranking e perigo liberado são calculados delas. As colunas do combate por
turnos do site ficam 0 ou vazias (migração 027). API: stages. A geral continua sem API.
- PK(id); player_id -> home_player
```
home_pvecombatlog: id bigint!, date timestamptz!, initial_player_health int!, player_health_lost int!, average_damage_player_caused float8!, average_damage_monster_caused float8!, loot_received jsonb!, loot_not_received jsonb!, player_id bigint!, health_recovered int!, mana_spent_on_healing int!, total_turns int!, initial_player_healthmax int!, final_player_health int, monsters_killed int!, total_damage_to_monsters int!, total_damage_to_player int!, monster text, combat_log jsonb, level int!, vocation text, healing_spells_used jsonb!, time_combat int!, status_combat text, location_id bigint -> home_location, danger smallint, score bigint, experience_gained bigint, gold_gained bigint
home_pvecombatgloballog: id bigint!, date timestamptz!, monster text, level int!, healing_spells_used jsonb!, vocation text, monsters_killed int!, initial_player_health int!, initial_player_healthmax int!, player_health_lost int!, total_damage_to_monsters int!, total_damage_to_player int!, average_damage_player_caused float8!, average_damage_monster_caused float8!, loot_received jsonb!, loot_not_received jsonb!, mana_spent_on_healing int!, health_recovered int!, total_turns int!, final_player_health int, combat_log jsonb, player_id bigint!, time_combat int!, status_combat text
```

### home_pvpcombatlog
Resultado de cada luta entre jogadores. A API guarda aqui os duelos ranqueados
(módulo `duels`): `attacker_id` é quem desafiou, `defender_id` quem aceitou,
`winner` = 1 (quem desafiou venceu), 2 (quem aceitou venceu) ou null (empate).
Duelo não tira experiência nem gasta munição ou poção, então essas colunas ficam 0 ou null.
Na luta ao vivo da arena, `combat_detail_json` traz `{arena: {seconds, reason}}` (quanto durou e se acabou por
vida, tempo ou desistência) no lugar dos turnos.
`combat_detail_json` guarda os turnos (`{"turns":[{"by","damage","crit","left"}]}`).
A temporada é o mês no horário de Brasília; pontos: vitória 3, empate 1.
- PK(id) (identity); attacker_id -> home_player; defender_id -> home_player
```
id bigint!, winner int, initial_attacker_health int!, initial_defender_health int!, attacker_health_lost int!, defender_health_lost int!, timestamp timestamptz!, attacker_id bigint!, defender_id bigint!, final_attacker_attack int!, attacker_average_damage float8!, final_attacker_defense int!, final_defender_attack int!, final_defender_defense int!, defender_average_damage float8!, initial_attacker_attack int!, initial_attacker_defense int!, total_turns int!, attacker_ammo_spent int!, defender_ammo_spent int!, initial_defender_attack int!, initial_defender_defense int!, attacker_critical_hits int!, attacker_total_damage float8!, defender_critical_hits int!, defender_total_damage float8!, attacker_exp_lost bigint!, defender_exp_lost bigint!, final_attacker_level int!, final_defender_level int!, initial_attacker_level int!, initial_defender_level int!, attacker_health_recovered int!, attacker_mana_spent int!, defender_health_recovered int!, defender_mana_spent int!, final_attacker_health int!, final_defender_health int!, attacker_potions_used jsonb, combat_detail_json jsonb, defender_potions_used jsonb
```

### home_monsterkillcount
Quantos de cada monstro o personagem matou. É a conta do bestiário; os prêmios já pagos são as linhas
`bestiary` de `home_gold_ledger`, e os abates de cada um ficam na API (`BESTIARY_RULES`). API: bestiary.
- PK(id); UNIQUE(monster_id, player_id); monster_id -> home_monster; player_id -> home_player
```
id bigint!, total_kills bigint!, monster_id bigint!, player_id bigint!
```

### home_bestiarytask / home_bestiarytasklog
Tarefa de bestiário em andamento e as já terminadas.
- PK(id); bestiary_id -> home_bestiary; monster_id -> home_monster; npc_id -> home_npc; player_id -> home_player
```
home_bestiarytask: id bigint!, defeated_quantity int!, experience_reward bigint!, start_date timestamptz!, completion_date timestamptz, monster_id bigint!, npc_id bigint!, player_id bigint!, bestiary_id bigint!
home_bestiarytasklog: id bigint!, defeated_quantity int!, experience_reward bigint!, completion_date timestamptz!, bestiary_id bigint!, monster_id bigint!, npc_id bigint!, player_id bigint!
```

### home_travellog
Viagens entre lugares do mapa do site.
- PK(id); destination_id -> home_location; origin_id -> home_location; player_id -> home_player
```
id bigint!, travel_time interval!, travel_end_time timestamptz!, travel_effect text!, destination_id bigint!, origin_id bigint!, player_id bigint!
```

## Social (`home_*`, sem API)

### home_friendrelation
Pedidos (`pending`) e amizades (`accepted`) entre personagens. API: friends.
- PK(id); UNIQUE(from_player_id, to_player_id); from_player_id -> home_player; to_player_id -> home_player
```
id bigint!, status varchar(10)!, created_at timestamptz!, from_player_id bigint!, to_player_id bigint!
```

### home_chatlog
Recados entre amigos. `unread` (migração 061) é verdadeiro até quem recebeu ler; vazio nas mensagens antigas do site. O chat da
cidade não é guardado. API: friends.
- PK(id); receiver_id -> home_player; sender_id -> home_player
```
id bigint!, timestamp timestamptz!, message text!, is_system bool!, receiver_id bigint, sender_id bigint, unread bool
```

### home_group / home_groupmembership / home_groupwaitinglist
Grupos de caça (dupla), membros e convites.
- home_group: PK(id); UNIQUE(name); UNIQUE(leader_id); leader_id -> home_player
- home_groupmembership: PK(id); group_id -> home_group; player_id -> home_player
- home_groupwaitinglist: PK(id); UNIQUE(player_id); group_id -> home_group; player_id -> home_player
```
home_group: id bigint!, name varchar(255)!, created_at timestamptz!, leader_id bigint!
home_groupmembership: id bigint!, joined_at timestamptz!, group_id bigint!, player_id bigint!
home_groupwaitinglist: id bigint!, invited_by_leader bool!, created_at timestamptz!, updated_at timestamptz!, group_id bigint!, player_id bigint!
```

### home_guild / home_guildmember / home_guildjoinrequest / home_guildlog
Guildas, membros, pedidos de entrada e registro de ações.
A API (`src/modules/guilds`, sem migração) lê e escreve essas quatro tabelas:
fundar uma guilda (20 gemas, `reason = 'guild_create'` no `home_gold_ledger`, em gemas;
`guild_refund` se o nome foi pego no mesmo instante), pedir entrada, aceitar ou
recusar o pedido (só o líder), tirar um membro (só o líder) e sair. `role` é
`leader` ou `member`; `status` do pedido é `pending`; `action_type` do registro é
create, join, leave, kick ou close. Quando o líder sai, o membro mais antigo vira
líder; quando o último sai, a guilda fica com `is_deleted` verdadeiro e o nome
continua ocupado (UNIQUE). O chat da guilda usa a mesma leitura, com `is_deleted` falso.
- home_guild: PK(id); UNIQUE(name); leader_id -> home_player; server_id -> home_server
- home_guildmember: PK(id); UNIQUE(player_id); guild_id -> home_guild; player_id -> home_player
- home_guildjoinrequest: PK(id); UNIQUE(player_id); guild_id -> home_guild; player_id -> home_player
- home_guildlog: PK(id); guild_id -> home_guild; performed_by_id -> home_player
```
home_guild: id bigint!, name varchar(20)!, description text!, creation_date timestamptz!, deletion_date timestamptz, is_deleted bool!, leader_id bigint!, server_id bigint!, logo varchar(50)!
home_guildmember: id bigint!, role varchar(20)!, personal_description text!, guild_id bigint!, player_id bigint!
home_guildjoinrequest: id bigint!, status varchar(20)!, requested_at timestamptz!, guild_id bigint!, player_id bigint!
home_guildlog: id bigint!, action_type varchar(20)!, details text!, timestamp timestamptz!, guild_id bigint, performed_by_id bigint
```

### home_feedback
Sugestões, problemas e elogios enviados pelos jogadores, de dentro do jogo (até 10 por dia por
personagem). `feedback_type`: `suggestion`, `bug` ou `praise`. `email` é o da conta, para poder
responder. Para ler os últimos:
`select created_at, feedback_type, message, email from home_feedback order by id desc limit 50;`
API: feedback.
- PK(id); player_id -> home_player
```
id bigint!, feedback_type varchar(10)!, message text!, created_at timestamptz!, player_id bigint!, email varchar(254)!
```

### home_banlog
Banimentos de usuários.
- PK(id); user_id -> home_customuser
```
id bigint!, ban_date timestamptz!, ban_duration interval!, ban_reason text!, user_id bigint!
```

### home_updatelog
Notas de atualização. As do jogo têm `update_type = 'game'` e `status = 'published'`. API: updates.
- PK(id)
```
id bigint!, date timestamptz!, update_type varchar(50)!, description text!, status varchar(50)!
```

## Tabelas internas do Django (não mexer)

Usadas pelo site antigo para login de administrador, permissões e sessões.
Nenhuma é usada pela API do jogo.

- `auth_group` (PK id; UNIQUE name), `auth_permission` (content_type_id -> django_content_type), `auth_group_permissions` (group_id -> auth_group; permission_id -> auth_permission)
- `home_customuser_groups` (customuser_id -> home_customuser; group_id -> auth_group), `home_customuser_user_permissions` (customuser_id -> home_customuser; permission_id -> auth_permission)
- `django_admin_log` (user_id -> home_customuser; content_type_id -> django_content_type), `django_content_type`, `django_migrations`, `django_session`
