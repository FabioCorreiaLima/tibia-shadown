-- New tables for the Godot game. They only add to the database: no existing
-- table or column is changed, and running this file twice is safe.

-- Hunting grounds the town portal opens (mirrors scripts/world/stage_registry.gd).
create table if not exists game_stage (
  id               varchar(64)  primary key,
  title            varchar(120) not null,
  description      text         not null default '',
  level_required   integer      not null default 1 check (level_required >= 1),
  sort_order       integer      not null default 0,
  available        boolean      not null default true,
  created_at       timestamptz  not null default now()
);

-- How far each character got in each stage.
create table if not exists game_stage_progress (
  player_id          bigint      not null references home_player(id) on delete cascade,
  stage_id           varchar(64) not null references game_stage(id) on delete cascade,
  runs               integer     not null default 0 check (runs >= 0),
  clears             integer     not null default 0 check (clears >= 0),
  best_time_seconds  integer     check (best_time_seconds >= 0),
  best_score         bigint      not null default 0 check (best_score >= 0),
  total_kills        bigint      not null default 0 check (total_kills >= 0),
  last_played_at     timestamptz not null default now(),
  primary key (player_id, stage_id)
);

create index if not exists game_stage_progress_stage_score_idx
  on game_stage_progress (stage_id, best_score desc);

-- One row per finished run, for history and leaderboards.
create table if not exists game_stage_run (
  id               bigint generated always as identity primary key,
  player_id        bigint      not null references home_player(id) on delete cascade,
  stage_id         varchar(64) not null references game_stage(id) on delete cascade,
  cleared          boolean     not null,
  time_seconds     integer     not null check (time_seconds >= 0),
  score            bigint      not null default 0 check (score >= 0),
  kills            integer     not null default 0 check (kills >= 0),
  experience_gained bigint     not null default 0 check (experience_gained >= 0),
  gold_gained      bigint      not null default 0 check (gold_gained >= 0),
  finished_at      timestamptz not null default now()
);

create index if not exists game_stage_run_player_idx on game_stage_run (player_id, finished_at desc);

insert into game_stage (id, title, description, level_required, sort_order, available) values
  ('lich_inferno',    'Inferno de Lich',   'Arena clássica com ondas variadas de monstros.',            1,  1, true),
  ('dark_forest',     'Floresta Sombria',  'Esqueletos, slimes, arqueiros e magos do mato.',            1,  2, true),
  ('ancient_ruins',   'Ruínas Antigas',    'Soldados esqueleto, slimes sombrios e espíritos da terra.', 1,  3, true),
  ('ice_caverns',     'Cavernas Geladas',  'Criaturas do gelo e um chefe no fim do caminho.',           1,  4, true),
  ('forgotten_crypt', 'Cripta Esquecida',  'Mortos-vivos guardam os túmulos dos antigos reis.',         20, 5, false),
  ('poison_swamp',    'Pântano Venenoso',  'Serpentes, sapos gigantes e névoa tóxica.',                 35, 6, false)
on conflict (id) do nothing;
