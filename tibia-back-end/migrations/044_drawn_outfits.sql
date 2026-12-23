-- 044: outfits with their own drawing, each for one vocation. Adds a column that
-- may be empty (empty = every vocation, as all outfits so far) and two rows.
set local lock_timeout = '10s';

alter table home_outfit add column if not exists vocation varchar(16);

insert into home_outfit (game_key, title, price_gems, vocation, game_order) values
  ('arqueiro_celeste', 'Arqueiro Celeste', 80, 'paladin', 9),
  ('arqueiro_espectral', 'Arqueiro Espectral', 80, 'paladin', 10)
on conflict (game_key) do nothing;
