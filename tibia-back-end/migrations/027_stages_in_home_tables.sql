-- 027: the stages move to the home_* tables made for this (written by
-- tools/content/build_stages_migration.py).
-- * home_location: each stage is a place of the new home_city 'Shadown'.
-- * home_monster and home_locationmonster: the game's monsters and bosses
--   (race = 'boss') and the stages they live in.
-- * home_pvecombatlog: every finished run. Records, and the danger level each
--   character reached, are read from it, so they need no table of their own.
-- * home_activepvecombat: the run under way, tied to the boss of its stage.
-- Runs and records are copied and compared; if one does not match, everything
-- is rolled back. game_stage, game_stage_run, game_stage_progress,
-- game_stage_open_run and home_stage_danger stay as they are, unused, until a
-- later migration. A run under way at that moment has to be started again.
set local lock_timeout = '10s';

-- 1. New columns; null on rows that are not from the game.
alter table home_location add column if not exists game_key varchar(64);
alter table home_location add column if not exists status boolean not null default true;
create unique index if not exists home_location_game_key_idx on home_location (game_key) where game_key is not null;
alter table home_monster add column if not exists game_key varchar(64);
create unique index if not exists home_monster_game_key_idx on home_monster (game_key) where game_key is not null;
alter table home_pvecombatlog add column if not exists location_id bigint references home_location(id);
alter table home_pvecombatlog add column if not exists danger smallint;
alter table home_pvecombatlog add column if not exists score bigint;
alter table home_pvecombatlog add column if not exists experience_gained bigint;
alter table home_pvecombatlog add column if not exists gold_gained bigint;
create index if not exists home_pvecombatlog_player_location_idx on home_pvecombatlog (player_id, location_id) where location_id is not null;
create index if not exists home_pvecombatlog_location_idx on home_pvecombatlog (location_id) where location_id is not null;
alter table home_activepvecombat add column if not exists run_id uuid;
alter table home_activepvecombat add column if not exists danger smallint;
create unique index if not exists home_activepvecombat_run_idx on home_activepvecombat (run_id) where run_id is not null;

-- 2. The stages, as places of one city.
insert into home_city (name, description, posx, posy, posx_map, posy_map)
select 'Shadown', 'A cidade do portal, de onde partem as caçadas.', 0, 0, 0, 0
 where not exists (select 1 from home_city where name = 'Shadown');

insert into home_location (game_key, name, description, level_requirement, pos, city_id, image, pvp, temple, status)
select s.id, s.title, s.description, s.level_required, s.sort_order,
       (select min(id) from home_city where name = 'Shadown'), null, false, false, s.available
  from game_stage s
on conflict (game_key) where game_key is not null do nothing;

-- 3. The monsters and where they live.
insert into home_monster (game_key, name, health, attack, defense, experience_reward, race, description, status)
select v.game_key, v.name, v.health, v.attack, v.defense, v.experience, v.race, v.description, true
  from (values
  ('bossenemy', 'Olho Coroado', 100, 10, null, 25, 'bossenemy', null),
  ('bushmage', 'Mago do Mato', 512, 16, null, 190, 'bushmage', null),
  ('bushsniper', 'Arqueiro do Mato', 175, 10, null, 65, 'bushsniper', null),
  ('darkbushmage', 'Mago Sombrio', 1555, 43, null, 580, 'bushmage', null),
  ('darkbushsniper', 'Arqueiro Sombrio', 1555, 59, null, 580, 'bushsniper', null),
  ('darkfiresprite', 'Chama Sombria', 1335, 65, null, 490, 'firesprite', null),
  ('darkslime', 'Slime Sombrio', 467, 41, null, 148, 'poisonslime', null),
  ('darkslimelarge', 'Slime Sombrio Grande', 2800, 55, null, 0, 'poisonslime', null),
  ('darksprite', 'Espírito Sombrio', 1155, 53, null, 439, 'electricsprite', null),
  ('earthboss', 'Olho Coroado da Terra', 7384, 42, null, 994, 'bossenemy', null),
  ('earthbushsniper', 'Arqueiro da Terra', 725, 33, null, 269, 'bushsniper', null),
  ('earthfiresprite', 'Chama da Terra', 623, 35, null, 228, 'firesprite', null),
  ('earthslime', 'Slime da Terra', 200, 21, null, 63, 'poisonslime', null),
  ('earthslimelarge', 'Slime da Terra Grande', 1200, 28, null, 0, 'poisonslime', null),
  ('earthsprite', 'Espírito da Terra', 541, 28, null, 199, 'electricsprite', null),
  ('electricsprite', 'Espírito Elétrico', 130, 10, null, 45, 'electricsprite', null),
  ('fireboss', 'Olho Coroado de Fogo', 9200, 60, null, 1238, 'bossenemy', null),
  ('firebushmage', 'Mago de Fogo', 1153, 40, null, 428, 'bushmage', null),
  ('firesprite', 'Espírito de Fogo', 697, 40, null, 256, 'firesprite', null),
  ('iceboss', 'Olho Coroado de Gelo', 6188, 30, null, 833, 'bossenemy', null),
  ('icebushmage', 'Mago de Gelo', 466, 17, null, 172, 'bushmage', null),
  ('icebushsniper', 'Arqueiro de Gelo', 466, 22, null, 172, 'bushsniper', null),
  ('icefiresprite', 'Chama de Gelo', 399, 24, null, 146, 'firesprite', null),
  ('iceslime', 'Slime de Gelo', 140, 16, null, 44, 'poisonslime', null),
  ('iceslimelarge', 'Slime de Gelo Grande', 839, 21, null, 0, 'poisonslime', null),
  ('icesprite', 'Espírito de Gelo', 347, 20, null, 125, 'electricsprite', null),
  ('lightboss', 'Olho Coroado da Luz', 4576, 21, null, 616, 'bossenemy', null),
  ('lightbushmage', 'Mago da Luz', 287, 11, null, 106, 'bushmage', null),
  ('lightbushsniper', 'Arqueiro da Luz', 287, 15, null, 106, 'bushsniper', null),
  ('lightfiresprite', 'Chama da Luz', 246, 15, null, 89, 'firesprite', null),
  ('lightslime', 'Slime da Luz', 86, 10, null, 27, 'poisonslime', null),
  ('lightslimelarge', 'Slime da Luz Grande', 517, 13, null, 0, 'poisonslime', null),
  ('lightsprite', 'Espírito da Luz', 214, 13, null, 74, 'electricsprite', null),
  ('poisonslime', 'Slime Venenoso', 100, 10, null, 25, 'poisonslime', null),
  ('skeleton', 'Esqueleto', 100, 10, null, 25, 'skeleton', null),
  ('skeletonelite', 'Esqueleto de Elite', 3460, 60, null, 1284, 'skeleton', null),
  ('skeletonsoldier', 'Soldado Esqueleto', 700, 30, null, 260, 'skeleton', null),
  ('waterboss', 'Olho Coroado da Água', 5616, 30, null, 756, 'bossenemy', null),
  ('waterbushmage', 'Mago da Água', 423, 16, null, 157, 'bushmage', null),
  ('waterbushsniper', 'Arqueiro da Água', 423, 20, null, 157, 'bushsniper', null),
  ('waterfiresprite', 'Chama da Água', 363, 22, null, 132, 'firesprite', null),
  ('waterslime', 'Slime da Água', 127, 14, null, 40, 'poisonslime', null),
  ('waterslimelarge', 'Slime da Água Grande', 761, 19, null, 0, 'poisonslime', null),
  ('watersprite', 'Espírito da Água', 314, 19, null, 112, 'electricsprite', null),
  ('windboss', 'Olho Coroado do Vento', 4992, 21, null, 672, 'bossenemy', null),
  ('windbushmage', 'Mago do Vento', 313, 12, null, 115, 'bushmage', null),
  ('windbushsniper', 'Arqueiro do Vento', 313, 16, null, 115, 'bushsniper', null),
  ('windfiresprite', 'Chama do Vento', 268, 16, null, 99, 'firesprite', null),
  ('windslime', 'Slime do Vento', 94, 11, null, 29, 'poisonslime', null),
  ('windslimelarge', 'Slime do Vento Grande', 563, 15, null, 0, 'poisonslime', null),
  ('windsprite', 'Espírito do Vento', 233, 15, null, 84, 'electricsprite', null),
  ('abyssal_behemoth', 'Behemoth Abissal', 2800, null, 5, 1800, 'boss', 'O lich abriu o chão do salão para buscar mais fogo e acordou o que dormia embaixo. As placas dele racham em brasa quando se irrita, e o sangue que espirra delas queima.'),
  ('armored_crab', 'Caranguejo Couraçado', 5200, null, 14, 3700, 'boss', 'Cresceu comendo o que os navios afundados deixaram. A casca coberta de cracas aguenta quase tudo, e a pinça grande parte madeira ao meio.'),
  ('ash_phoenix', 'Fênix de Cinzas', 10600, null, 12, 12800, 'boss', 'Uma ave feita das cinzas do campo queimado. Cada vez que parece cair, o fogo dentro dela volta a acender e cura as feridas.'),
  ('awakened_statue', 'Estátua Desperta', 6000, null, 14, 4800, 'boss', 'A maior estátua do salão acordou e desceu do pedestal. É lenta, mas cada golpe racha o chão, e só a magia corta a pedra com facilidade.'),
  ('bell_gargoyle', 'Gárgula do Campanário', 3000, null, 6, 1900, 'boss', 'Passou séculos parada no alto da torre olhando a praça. Agora desce voando quando o sino toca, e cada badalada sacode o chão.'),
  ('crowned_beholder', 'Olho Coroado', 1800, null, 3, 1000, 'boss', 'Um olho enorme que flutua sobre as ruínas com uma coroa de ferro. Quando perde a paciência, pulsa magia em volta de si.'),
  ('crystal_spider', 'Aranha de Cristal', 9600, null, 13, 11000, 'boss', 'Os cristais cresceram nas costas dela durante séculos de sono. Quando acorda, eles vibram e soltam estilhaços de luz por toda a caverna.'),
  ('dune_scarab', 'Escaravelho das Dunas', 2400, null, 8, 1500, 'boss', 'Um besouro do tamanho de uma carroça que dorme enterrado perto da água. Abre o casco para investir com o chifre e levanta areia quando se irrita.'),
  ('glacial_colossus', 'Colosso Glacial', 3600, null, 8, 2200, 'boss', 'Um gigante de blocos de gelo com um coração azul que brilha mais forte quando ele se irrita. O frio não o machuca.'),
  ('magma_smith', 'Ferreiro de Magma', 6400, null, 12, 5600, 'boss', 'Um ferreiro feito de pedra esfriada, com fogo correndo pelas rachaduras. O fogo não o machuca, e cada martelada solta brasas pela forja.'),
  ('mire_hydra', 'Hidra do Lodo', 5500, null, 7, 4200, 'boss', 'Três cabeças, um só corpo afundado no lodo. Cospe veneno de longe, morde de perto e faz crescer de novo o que você cortou.'),
  ('ore_golem', 'Golem de Minério', 8800, null, 16, 9600, 'boss', 'Os mineiros foram embora, mas a mina continuou de pé. As pedras com veios de ouro se juntaram em volta de uma lanterna esquecida e passaram a vigiar as galerias.'),
  ('ossuary_king', 'Rei Ossário', 4800, null, 6, 3200, 'boss', 'O último rei enterrado na cripta ainda governa os mortos. A magia da morte não o fere, e seu cetro dispara almas perdidas.'),
  ('profane_archbishop', 'Arcebispo Profano', 6900, null, 10, 6500, 'boss', 'O arcebispo trocou a fé por fogo verde e tomou a catedral para si. A morte não o atinge, e ele se cura com o que sobra das velas apagadas.'),
  ('spectral_abbess', 'Abadessa Espectral', 5100, null, 5, 3400, 'boss', 'A antiga abadessa nunca deixou o claustro. Flutua entre as colunas com uma lanterna de luz fria e cura a si mesma rezando.'),
  ('spore_queen', 'Rainha dos Esporos', 7200, null, 10, 6900, 'boss', 'Governa o bosque escuro onde os cogumelos brilham. Solta nuvens de esporos que envenenam e faz o próprio chapéu crescer de novo.'),
  ('stained_glass_knight', 'Cavaleiro do Vitral', 3900, null, 9, 2500, 'boss', 'Um cavaleiro feito dos vitrais quebrados da catedral. A luz sagrada não o fere, e cada pedaço que cai vira uma lâmina.'),
  ('storm_griffin', 'Grifo da Tempestade', 8000, null, 11, 8300, 'boss', 'Metade águia, metade leão, faz ninho no alto da cidadela entre as nuvens. Os raios não o ferem, e cada bater de asas traz uma rajada de vento.'),
  ('thorn_matriarch', 'Matriarca dos Espinhos', 2600, null, 4, 1600, 'boss', 'A árvore mais velha da floresta acordou com raiva. Seus espinhos voam longe e suas raízes rachando o chão avisam o golpe.')
  ) as v(game_key, name, health, attack, defense, experience, race, description)
on conflict (game_key) where game_key is not null do nothing;

insert into home_locationmonster (quantity, location_id, monster_id)
select 1, l.id, m.id
  from (values
  ('ancient_ruins', 'skeletonsoldier'),
  ('ancient_ruins', 'darkslime'),
  ('ancient_ruins', 'earthsprite'),
  ('ancient_ruins', 'earthfiresprite'),
  ('ancient_ruins', 'earthbushsniper'),
  ('ancient_ruins', 'crowned_beholder'),
  ('bosque_dos_cogumelos', 'poisonslime'),
  ('bosque_dos_cogumelos', 'windslime'),
  ('bosque_dos_cogumelos', 'windsprite'),
  ('bosque_dos_cogumelos', 'darkbushsniper'),
  ('bosque_dos_cogumelos', 'windbushmage'),
  ('bosque_dos_cogumelos', 'windslimelarge'),
  ('bosque_dos_cogumelos', 'spore_queen'),
  ('campo_de_cinzas', 'firesprite'),
  ('campo_de_cinzas', 'firebushmage'),
  ('campo_de_cinzas', 'earthfiresprite'),
  ('campo_de_cinzas', 'darkfiresprite'),
  ('campo_de_cinzas', 'darkslimelarge'),
  ('campo_de_cinzas', 'skeletonelite'),
  ('campo_de_cinzas', 'fireboss'),
  ('campo_de_cinzas', 'ash_phoenix'),
  ('catedral_profanada', 'darkslime'),
  ('catedral_profanada', 'darksprite'),
  ('catedral_profanada', 'darkfiresprite'),
  ('catedral_profanada', 'darkbushmage'),
  ('catedral_profanada', 'skeletonelite'),
  ('catedral_profanada', 'darkslimelarge'),
  ('catedral_profanada', 'profane_archbishop'),
  ('caverna_de_cristal', 'lightsprite'),
  ('caverna_de_cristal', 'icesprite'),
  ('caverna_de_cristal', 'electricsprite'),
  ('caverna_de_cristal', 'lightslimelarge'),
  ('caverna_de_cristal', 'iceslimelarge'),
  ('caverna_de_cristal', 'icebushmage'),
  ('caverna_de_cristal', 'crystal_spider'),
  ('cidadela_celeste', 'electricsprite'),
  ('cidadela_celeste', 'lightsprite'),
  ('cidadela_celeste', 'windfiresprite'),
  ('cidadela_celeste', 'lightbushmage'),
  ('cidadela_celeste', 'iceslimelarge'),
  ('cidadela_celeste', 'icesprite'),
  ('cidadela_celeste', 'storm_griffin'),
  ('claustro_dos_monges', 'windslime'),
  ('claustro_dos_monges', 'windsprite'),
  ('claustro_dos_monges', 'windbushsniper'),
  ('claustro_dos_monges', 'windbushmage'),
  ('claustro_dos_monges', 'earthslime'),
  ('claustro_dos_monges', 'spectral_abbess'),
  ('dark_forest', 'skeleton'),
  ('dark_forest', 'poisonslime'),
  ('dark_forest', 'bushsniper'),
  ('dark_forest', 'bushmage'),
  ('dark_forest', 'firesprite'),
  ('dark_forest', 'thorn_matriarch'),
  ('forgotten_crypt', 'skeleton'),
  ('forgotten_crypt', 'skeletonelite'),
  ('forgotten_crypt', 'skeletonsoldier'),
  ('forgotten_crypt', 'darksprite'),
  ('forgotten_crypt', 'darkslime'),
  ('forgotten_crypt', 'darkfiresprite'),
  ('forgotten_crypt', 'ossuary_king'),
  ('forja_vulcanica', 'firesprite'),
  ('forja_vulcanica', 'firebushmage'),
  ('forja_vulcanica', 'earthfiresprite'),
  ('forja_vulcanica', 'earthslimelarge'),
  ('forja_vulcanica', 'skeletonelite'),
  ('forja_vulcanica', 'magma_smith'),
  ('ice_caverns', 'iceslime'),
  ('ice_caverns', 'icesprite'),
  ('ice_caverns', 'icefiresprite'),
  ('ice_caverns', 'icebushsniper'),
  ('ice_caverns', 'iceboss'),
  ('ice_caverns', 'glacial_colossus'),
  ('lich_inferno', 'bushmage'),
  ('lich_inferno', 'bushsniper'),
  ('lich_inferno', 'darkbushmage'),
  ('lich_inferno', 'darkbushsniper'),
  ('lich_inferno', 'darkfiresprite'),
  ('lich_inferno', 'darkslime'),
  ('lich_inferno', 'darkslimelarge'),
  ('lich_inferno', 'darksprite'),
  ('lich_inferno', 'earthbushsniper'),
  ('lich_inferno', 'earthfiresprite'),
  ('lich_inferno', 'earthslime'),
  ('lich_inferno', 'earthslimelarge'),
  ('lich_inferno', 'earthsprite'),
  ('lich_inferno', 'electricsprite'),
  ('lich_inferno', 'firebushmage'),
  ('lich_inferno', 'firesprite'),
  ('lich_inferno', 'icebushmage'),
  ('lich_inferno', 'icebushsniper'),
  ('lich_inferno', 'icefiresprite'),
  ('lich_inferno', 'iceslime'),
  ('lich_inferno', 'iceslimelarge'),
  ('lich_inferno', 'icesprite'),
  ('lich_inferno', 'lightbushmage'),
  ('lich_inferno', 'lightbushsniper'),
  ('lich_inferno', 'lightfiresprite'),
  ('lich_inferno', 'lightslime'),
  ('lich_inferno', 'lightslimelarge'),
  ('lich_inferno', 'lightsprite'),
  ('lich_inferno', 'poisonslime'),
  ('lich_inferno', 'skeleton'),
  ('lich_inferno', 'skeletonelite'),
  ('lich_inferno', 'skeletonsoldier'),
  ('lich_inferno', 'waterbushmage'),
  ('lich_inferno', 'waterbushsniper'),
  ('lich_inferno', 'waterfiresprite'),
  ('lich_inferno', 'waterslime'),
  ('lich_inferno', 'waterslimelarge'),
  ('lich_inferno', 'watersprite'),
  ('lich_inferno', 'windbushmage'),
  ('lich_inferno', 'windbushsniper'),
  ('lich_inferno', 'windfiresprite'),
  ('lich_inferno', 'windslime'),
  ('lich_inferno', 'windslimelarge'),
  ('lich_inferno', 'windsprite'),
  ('lich_inferno', 'abyssal_behemoth'),
  ('mina_abandonada', 'skeletonsoldier'),
  ('mina_abandonada', 'skeletonelite'),
  ('mina_abandonada', 'earthslimelarge'),
  ('mina_abandonada', 'earthsprite'),
  ('mina_abandonada', 'earthbushsniper'),
  ('mina_abandonada', 'darkfiresprite'),
  ('mina_abandonada', 'ore_golem'),
  ('nave_da_catedral', 'lightbushmage'),
  ('nave_da_catedral', 'lightsprite'),
  ('nave_da_catedral', 'lightslimelarge'),
  ('nave_da_catedral', 'skeletonsoldier'),
  ('nave_da_catedral', 'lightfiresprite'),
  ('nave_da_catedral', 'stained_glass_knight'),
  ('oasis_das_dunas', 'earthslime'),
  ('oasis_das_dunas', 'earthsprite'),
  ('oasis_das_dunas', 'earthbushsniper'),
  ('oasis_das_dunas', 'firesprite'),
  ('oasis_das_dunas', 'skeleton'),
  ('oasis_das_dunas', 'dune_scarab'),
  ('poison_swamp', 'poisonslime'),
  ('poison_swamp', 'waterslime'),
  ('poison_swamp', 'waterslimelarge'),
  ('poison_swamp', 'waterbushsniper'),
  ('poison_swamp', 'waterbushmage'),
  ('poison_swamp', 'earthslimelarge'),
  ('poison_swamp', 'mire_hydra'),
  ('porto_naufragado', 'waterslime'),
  ('porto_naufragado', 'watersprite'),
  ('porto_naufragado', 'waterbushsniper'),
  ('porto_naufragado', 'waterbushmage'),
  ('porto_naufragado', 'waterslimelarge'),
  ('porto_naufragado', 'skeletonsoldier'),
  ('porto_naufragado', 'armored_crab'),
  ('praca_da_capela', 'lightslime'),
  ('praca_da_capela', 'lightsprite'),
  ('praca_da_capela', 'lightbushsniper'),
  ('praca_da_capela', 'skeleton'),
  ('praca_da_capela', 'lightfiresprite'),
  ('praca_da_capela', 'bell_gargoyle'),
  ('salao_das_estatuas', 'skeletonsoldier'),
  ('salao_das_estatuas', 'earthsprite'),
  ('salao_das_estatuas', 'earthslimelarge'),
  ('salao_das_estatuas', 'earthbushsniper'),
  ('salao_das_estatuas', 'windfiresprite'),
  ('salao_das_estatuas', 'awakened_statue')
  ) as v(stage, monster)
  join home_location l on l.game_key = v.stage
  join home_monster m on m.game_key = v.monster
 where not exists (select 1 from home_locationmonster x where x.location_id = l.id and x.monster_id = m.id);

-- 4. The finished runs. Columns of the site's own combat stay 0 or empty.
lock table game_stage_run, game_stage_progress, home_stage_danger in share mode;

insert into home_pvecombatlog (
  date, player_id, location_id, monster, status_combat, time_combat, score, monsters_killed,
  experience_gained, gold_gained, danger, level, vocation, initial_player_health, player_health_lost,
  average_damage_player_caused, average_damage_monster_caused, loot_received, loot_not_received,
  health_recovered, mana_spent_on_healing, total_turns, initial_player_healthmax,
  total_damage_to_monsters, total_damage_to_player, healing_spells_used)
select r.finished_at, r.player_id, l.id, l.name, case when r.cleared then 'victory' else 'defeat' end,
       r.time_seconds, r.score, r.kills, r.experience_gained, r.gold_gained, null, p.level, v.name,
       0, 0, 0, 0, '[]', '[]', 0, 0, 0, 0, 0, 0, '[]'
  from game_stage_run r
  join home_location l on l.game_key = r.stage_id
  join home_player p on p.id = r.player_id
  left join home_vocation v on v.id = p.vocation_id
 order by r.id;

-- The highest danger level cleared goes on that character's last win there.
update home_pvecombatlog g set danger = d.best_cleared
  from home_stage_danger d join home_location l on l.game_key = d.stage_id
 where g.id = (select max(x.id) from home_pvecombatlog x
                where x.player_id = d.player_id and x.location_id = l.id and x.status_combat = 'victory');

-- 5. Compare.
do $$
begin
  if exists (select 1 from home_location l where l.game_key is not null and not exists (
       select 1 from home_locationmonster lm join home_monster m on m.id = lm.monster_id
        where lm.location_id = l.id and m.race = 'boss')) then
    raise exception '027: a stage has no boss';
  end if;
  if (select count(*) from home_pvecombatlog where location_id is not null) <> (select count(*) from game_stage_run) then
    raise exception '027: the number of runs did not match after the copy';
  end if;
  if exists (
    select player_id, stage_id, runs::bigint, clears::bigint, best_time_seconds, best_score, total_kills from game_stage_progress
    except
    select g.player_id, l.game_key, count(*), count(*) filter (where g.status_combat = 'victory'),
           min(g.time_combat) filter (where g.status_combat = 'victory'), max(g.score), sum(g.monsters_killed)::bigint
      from home_pvecombatlog g join home_location l on l.id = g.location_id group by g.player_id, l.game_key) then
    raise exception '027: a record did not match after the copy';
  end if;
  if exists (
    select player_id, stage_id, best_cleared from home_stage_danger
    except
    select g.player_id, l.game_key, max(g.danger)
      from home_pvecombatlog g join home_location l on l.id = g.location_id
     where g.status_combat = 'victory' group by g.player_id, l.game_key) then
    raise exception '027: a danger level did not match after the copy';
  end if;
end $$;
