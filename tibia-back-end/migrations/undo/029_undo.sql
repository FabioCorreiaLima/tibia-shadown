-- Undo 029: makes the dropped tables again, empty but for the list of stages.
-- The data comes back from the home_* tables by running, after this one and in
-- this order, 028_undo.sql, 027_undo.sql and 026_undo.sql. What only the old
-- save JSON held (nothing the game still uses) does not come back.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '029_drop_game_tables.sql';
create table game_player_state (
  player_id  bigint      primary key references home_player(id) on delete cascade,
  state      jsonb       not null,
  updated_at timestamptz not null default now()
);

create table if not exists game_stage (
  id               varchar(64)  primary key,
  title            varchar(120) not null,
  description      text         not null default '',
  level_required   integer      not null default 1 check (level_required >= 1),
  sort_order       integer      not null default 0,
  available        boolean      not null default true,
  created_at       timestamptz  not null default now()
);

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

create table if not exists game_stage_open_run (
  id          uuid        primary key,
  player_id   bigint      not null references home_player(id) on delete cascade,
  stage_id    varchar(64) not null references game_stage(id) on delete cascade,
  started_at  timestamptz not null
);

create index if not exists game_stage_open_run_player_idx on game_stage_open_run (player_id);

create table if not exists game_password_reset (
  id          uuid        primary key,
  user_id     bigint      not null references home_customuser(id) on delete cascade,
  -- sha256 of the code; the code itself is never stored.
  code_hash   char(64)    not null,
  expires_at  timestamptz not null,
  attempts    int         not null default 0,
  used_at     timestamptz,
  created_at  timestamptz not null default now()
);

create index if not exists game_password_reset_user_idx on game_password_reset (user_id);

create table if not exists game_gem_wallet (
  player_id   bigint      primary key references home_player(id) on delete cascade,
  balance     int         not null default 0 check (balance >= 0),
  updated_at  timestamptz not null default now()
);

create table if not exists game_gem_ledger (
  id             bigserial   primary key,
  player_id      bigint      not null references home_player(id) on delete cascade,
  amount         int         not null,
  reason         varchar(32) not null,
  ref            varchar(96),
  balance_after  int         not null,
  created_at     timestamptz not null default now()
);

create index if not exists game_gem_ledger_player_idx on game_gem_ledger (player_id, created_at);

create unique index if not exists game_gem_ledger_once_idx on game_gem_ledger (player_id, reason, ref) where ref is not null;

create table if not exists home_stage_danger (
  player_id bigint not null references home_player(id) on delete cascade,
  stage_id varchar(64) not null references game_stage(id) on delete cascade,
  best_cleared smallint not null check (best_cleared between 0 and 20),
  updated_at timestamptz not null default now(),
  primary key (player_id, stage_id)
);

alter table game_stage_open_run add column if not exists danger smallint not null default 0;

insert into game_stage (id, title, description, level_required, sort_order, available)
select game_key, name, description, level_requirement, pos, status from home_location where game_key is not null;
