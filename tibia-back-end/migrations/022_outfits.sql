-- 022: outfits (trajes). The catalog of outfits a character can wear in town
-- and in the stages, and which ones each character owns. New tables only; the
-- outfit a character wears goes in home_player.outfit_name, which was empty for
-- everyone ('' means the adventurer's outfit, free for all). The gems paid go
-- to game_gem_ledger with reason "outfit".
create table if not exists home_outfit (
  game_key   varchar(32) primary key,
  title      varchar(64) not null,
  price_gems int not null default 0,
  -- Color the clothes take on (skin and hair keep their colors), as #rrggbb,
  -- and how strongly (0 keeps the original colors).
  tint       varchar(9) not null default '#ffffff',
  strength   real not null default 0,
  game_order int not null default 0,
  status     boolean not null default true
);

insert into home_outfit (game_key, title, price_gems, tint, strength, game_order) values
  ('aventureiro', 'Traje de aventureiro', 0, '#ffffff', 0, 1),
  ('cinzas', 'Traje das cinzas', 15, '#c4c4cc', 0.85, 2),
  ('rubi', 'Traje rubi', 25, '#ff5a5a', 0.8, 3),
  ('esmeralda', 'Traje esmeralda', 25, '#5af07f', 0.8, 4),
  ('safira', 'Traje safira', 25, '#668cff', 0.8, 5),
  ('sol_poente', 'Traje do sol poente', 40, '#ffa640', 0.85, 6),
  ('noite_profunda', 'Traje da noite profunda', 40, '#7a5ac8', 0.85, 7),
  ('ouro_real', 'Traje de ouro real', 60, '#ffd95a', 0.9, 8)
on conflict (game_key) do nothing;

create table if not exists home_player_outfit (
  player_id  bigint not null references home_player(id) on delete cascade,
  outfit_key varchar(32) not null references home_outfit(game_key),
  created_at timestamptz not null default now(),
  primary key (player_id, outfit_key)
);
