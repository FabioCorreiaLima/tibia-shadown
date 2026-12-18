-- Three more stages with their own themes and bosses: Mina Abandonada,
-- Caverna de Cristal and Campo de Cinzas. Only adds game_stage rows, the
-- same way 007 did; existing rows stay as they are, and running this file
-- twice is safe.
insert into game_stage (id, title, description, level_required, sort_order, available) values
  ('mina_abandonada', 'Mina Abandonada', 'Galerias de pedra com trilhos, carrinhos de minério e buracos sem fundo. Chefe: Golem de Minério.', 72, 17, true),
  ('caverna_de_cristal', 'Caverna de Cristal', 'Uma caverna escura iluminada por cristais roxos em volta de lagos que brilham. Chefe: Aranha de Cristal.', 80, 18, true),
  ('campo_de_cinzas', 'Campo de Cinzas', 'Uma planície queimada, com árvores mortas, colunas de fogo e rachaduras em chamas. Chefe: Fênix de Cinzas.', 90, 19, true)
on conflict (id) do nothing;
