-- Five church stages (Praça da Capela to Catedral Profanada), each with its
-- own boss. Only adds game_stage rows; site tables stay as they are, and
-- running this file twice is safe.
insert into game_stage (id, title, description, level_required, sort_order, available) values
  ('praca_da_capela', 'Praça da Capela', 'A praça calçada em frente à capela branca. Chefe: Gárgula do Campanário.', 10, 7, true),
  ('nave_da_catedral', 'Nave da Catedral', 'Tapete azul, bancos de madeira e o altar das bacias. Chefe: Cavaleiro do Vitral.', 15, 8, true),
  ('claustro_dos_monges', 'Claustro dos Monges', 'O jardim cercado de colunas onde os monges rezavam. Chefe: Abadessa Espectral.', 25, 9, true),
  ('salao_das_estatuas', 'Salão das Estátuas', 'Fileiras de estátuas de heróis com suas armas. Chefe: Estátua Desperta.', 40, 10, true),
  ('catedral_profanada', 'Catedral Profanada', 'A catedral à noite, com bancos quebrados e runas verdes. Chefe: Arcebispo Profano.', 50, 11, true)
on conflict (id) do nothing;
