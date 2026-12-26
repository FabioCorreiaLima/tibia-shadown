-- 060: the story of Mestra Iara, one mission at a time, in the site's own tables
-- (home_quest, home_quest_rewards, home_npc). Only empty columns and new rows; the
-- rows of the site have no game_key and stay out of the game.
--   kind = 'kills'   beat target_amount monsters target_key (home_monster)
--   kind = 'clear'   win the stage target_key (home_location) target_amount times
--   kind = 'danger'  win it at the danger level target_amount or above
set local lock_timeout = '10s';

alter table home_quest add column if not exists game_key varchar(64);
alter table home_quest add column if not exists game_order int;
alter table home_quest add column if not exists kind varchar(16);
alter table home_quest add column if not exists target_key varchar(64);
alter table home_quest add column if not exists target_amount int;
alter table home_quest add column if not exists gold_reward int;
alter table home_quest add column if not exists training_reward int;
alter table home_quest_rewards add column if not exists quantity int;
create unique index if not exists home_quest_game_key_idx on home_quest (game_key) where game_key is not null;

-- Without a game_key: the ones that have it are the merchants.
insert into home_npc (name, npc_type, location_id, status)
select 'Mestra Iara', 'quest', null, true
 where not exists (select 1 from home_npc where name = 'Mestra Iara' and npc_type = 'quest');

insert into home_quest (name, description, required_level, experience_reward, npc_id, game_key, game_order, kind, target_key, target_amount, gold_reward, training_reward)
select v.title, v.description, v.level, v.experience, (select min(id) from home_npc where name = 'Mestra Iara' and npc_type = 'quest'),
       v.key, v.pos, v.kind, v.target, v.amount, v.gold, v.training
  from (values
    ('ossos_na_mata', 1, 'Ossos na mata', 'Os mortos da Floresta Sombria levantaram, e isso não é coisa de bruxa de aldeia. Derrube os esqueletos que rondam as trilhas e me conte o que viu.', 1, 'kills', 'skeleton', 60, 110, 20, 17),
    ('raizes_do_medo', 2, 'As raízes do medo', 'No meio da mata acordou a Matriarca dos Espinhos. Vença-a e traga o que ela guardava: um caco de pedra que não esquenta na mão.', 1, 'clear', 'dark_forest', 1, 110, 30, 19),
    ('o_caco_de_pedra', 3, 'O caco de pedra', 'O caco é de um selo antigo. Há outros nas Ruínas Antigas, e os orcs já estão cavando atrás deles. Tire os guerreiros do caminho.', 1, 'kills', 'orcwarrior', 80, 110, 40, 21),
    ('o_olho_que_vigia', 4, 'O olho que vigia', 'O Olho Coroado viu o selo ser feito. Agora vê ele quebrar. Feche esse olho antes que ele conte a quem não deve.', 1, 'clear', 'ancient_ruins', 1, 110, 50, 23),
    ('frio_sem_inverno', 5, 'Frio sem inverno', 'Neva dentro das cavernas e fora delas é verão. O Colosso Glacial segura outro caco no peito. Quebre o gelo.', 1, 'clear', 'ice_caverns', 1, 110, 60, 25),
    ('sede_no_oasis', 6, 'Sede no oásis', 'As caravanas do Oásis das Dunas não chegam mais. As formigas gigantes fizeram ninho na água. Abra o caminho.', 5, 'kills', 'giantant', 100, 150, 65, 27),
    ('o_sino_mudo', 7, 'O sino mudo', 'O sino da capela parou no mesmo dia em que o selo rachou. Uma gárgula está sentada em cima dele.', 10, 'clear', 'praca_da_capela', 1, 200, 75, 29),
    ('vidro_e_aco', 8, 'Vidro e aço', 'O Cavaleiro do Vitral desceu da janela para proteger a catedral, mas já não sabe de quem. Lembre a ele que acabou.', 15, 'clear', 'nave_da_catedral', 1, 250, 80, 31),
    ('capuzes_vermelhos', 9, 'Capuzes vermelhos', 'Alguém está juntando os cacos antes de nós. Usam capuz e se escondem no Bosque das Ruínas. Descubra quantos são, um por um.', 18, 'kills', 'cultist', 120, 280, 85, 33),
    ('o_rei_sem_carne', 10, 'O rei sem carne', 'O Rei Ossário jurou guardar o selo até a morte. Cumpriu, e continua de pé. Duas vezes você terá de deitá-lo.', 20, 'clear', 'forgotten_crypt', 2, 300, 90, 35),
    ('rezas_ao_vento', 11, 'Rezas ao vento', 'Os monges escreveram como o selo se fecha. A Abadessa Espectral não deixa ninguém ler. Faça silêncio no claustro.', 25, 'clear', 'claustro_dos_monges', 1, 350, 95, 37),
    ('tambores_de_guerra', 12, 'Tambores de guerra', 'Os xamãs de fogo acharam um caco e chamam isso de presente. Apague as fogueiras antes que a tribo marche.', 28, 'kills', 'fireorcshaman', 150, 380, 100, 39),
    ('mare_baixa', 13, 'Maré baixa', 'Um navio dos capuzes afundou no porto com três cacos no porão. O Caranguejo Couraçado mora nele agora.', 30, 'clear', 'porto_naufragado', 2, 400, 105, 41),
    ('o_que_ferve_no_lodo', 14, 'O que ferve no lodo', 'A Hidra do Lodo engoliu um dos cacos, e por isso as cabeças voltam a crescer. Bata até não voltarem.', 35, 'clear', 'poison_swamp', 2, 450, 110, 43),
    ('pedra_que_anda', 15, 'Pedra que anda', 'No Salão das Estátuas, as estátuas trocam de lugar à noite. As maiores são golens. Desmonte-os.', 40, 'kills', 'stonegolem', 150, 500, 120, 45),
    ('o_ferreiro_do_selo', 16, 'O ferreiro do selo', 'Os cacos precisam de fogo de vulcão para se unir. Só há uma forja assim, e o dono dela não empresta.', 45, 'clear', 'forja_vulcanica', 2, 550, 125, 47),
    ('a_missa_ao_contrario', 17, 'A missa ao contrário', 'Quem manda nos capuzes é o Arcebispo Profano. Ele reza de trás para frente e o selo se abre mais um pouco. Interrompa.', 50, 'clear', 'catedral_profanada', 2, 600, 135, 49),
    ('memoria_de_esporos', 18, 'Memória de esporos', 'O Ancião do Bosque lembra de tudo, mas as formigas estão comendo a memória dele. Já são mais do que no oásis.', 55, 'kills', 'giantant', 400, 650, 140, 51),
    ('a_ultima_profecia', 19, 'A última profecia', 'O Profeta do Templo viu o fim desta história e enlouqueceu. Traga o que sobrou do livro dele.', 60, 'clear', 'templo_em_ruinas', 3, 700, 150, 53),
    ('a_porta_do_ceu', 20, 'A porta do céu', 'O livro diz que o selo tem um par, lá em cima. O Senhor da Tempestade guarda a porta e não atende visitas.', 65, 'clear', 'cidadela_celeste', 3, 750, 155, 55),
    ('fundo_da_mina', 21, 'No fundo da mina', 'Os anões pararam de responder às minhas cartas. Desça à Mina Abandonada e veja o que os soldados deles viraram.', 72, 'kills', 'dwarfsoldier', 250, 820, 165, 57),
    ('teias_de_cristal', 22, 'Teias de cristal', 'A luz do segundo selo está presa numa caverna que canta. A Aranha de Cristal tece com ela.', 80, 'clear', 'caverna_de_cristal', 3, 900, 180, 59),
    ('onde_nada_queima', 23, 'Onde nada mais queima', 'O Titã de Fogo e Gelo já foi dois irmãos. Só quem aceita o perigo ouve o que eles têm a dizer. Vença o Campo de Cinzas no perigo 1.', 90, 'danger', 'campo_de_cinzas', 1, 1000, 195, 60),
    ('convite_do_vampiro', 24, 'O convite do vampiro', 'O Lorde Vampiro mandou um convite com o meu nome. Vá no meu lugar, e não aceite a bebida.', 100, 'clear', 'terra_dos_mortos', 4, 1100, 210, 60),
    ('sangue_e_feitico', 25, 'Sangue e feitiço', 'O Feiticeiro da Carne rachou o selo. Fez isso para trazer alguém de volta. Eu conheço esse alguém: era meu irmão.', 120, 'clear', 'terra_amaldicoada', 4, 1300, 240, 60),
    ('o_fundo_do_mundo', 26, 'O fundo do mundo', 'Embaixo do mar está o lugar do selo, e sentado nele o Rei Afogado, que um dia chamei de irmão. Vença-o no perigo 2, encaixe os cacos e feche a porta. Sombraval vai dormir em paz.', 130, 'danger', 'templo_submerso', 2, 1400, 255, 60)
  ) as v(key, pos, title, description, level, kind, target, amount, gold, experience, training)
on conflict (game_key) where game_key is not null do nothing;

insert into home_quest_rewards (quest_id, item_id, quantity)
select q.id, i.id, v.quantity
  from (values
  ('ossos_na_mata', 'potion_health', 3),
  ('raizes_do_medo', 'chave_de_madeira', 1),
  ('o_olho_que_vigia', 'potion_health', 3),
  ('frio_sem_inverno', 'chave_de_madeira', 1),
  ('o_sino_mudo', 'potion_stamina', 1),
  ('vidro_e_aco', 'chave_de_ferro', 1),
  ('o_rei_sem_carne', 'chave_de_bronze', 1),
  ('rezas_ao_vento', 'potion_stamina', 1),
  ('mare_baixa', 'chave_de_bronze', 1),
  ('o_que_ferve_no_lodo', 'potion_stamina', 1),
  ('o_ferreiro_do_selo', 'chave_de_prata', 1),
  ('a_missa_ao_contrario', 'potion_stamina', 1),
  ('a_ultima_profecia', 'chave_de_prata', 1),
  ('a_porta_do_ceu', 'potion_stamina', 1),
  ('teias_de_cristal', 'chave_de_ouro', 1),
  ('onde_nada_queima', 'potion_stamina', 2),
  ('convite_do_vampiro', 'chave_de_ouro', 1),
  ('sangue_e_feitico', 'chave_de_platina', 1),
  ('o_fundo_do_mundo', 'chave_de_platina', 2)
  ) as v(quest, item, quantity)
  join home_quest q on q.game_key = v.quest
  join home_item i on i.game_key = v.item
on conflict (item_id, quest_id) do nothing;
