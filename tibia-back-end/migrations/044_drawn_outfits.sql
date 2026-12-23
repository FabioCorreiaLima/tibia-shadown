-- 044: outfits with their own drawing, each for one vocation. Adds a column that
-- may be empty (empty = every vocation, as all outfits so far) and four rows.
set local lock_timeout = '10s';

alter table home_outfit add column if not exists vocation varchar(16);

insert into home_outfit (game_key, title, price_gems, vocation, game_order) values
  ('cavaleiro_sombrio', 'Cavaleiro das Sombras', 80, 'knight', 9),
  ('arqueiro_encapuzado', 'Arqueiro Encapuzado', 60, 'paladin', 10),
  ('arqueiro_celeste', 'Arqueiro Celeste', 80, 'paladin', 11),
  ('arqueiro_espectral', 'Arqueiro Espectral', 80, 'paladin', 12)
on conflict (game_key) do nothing;
