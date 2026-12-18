-- Danger levels: after clearing a stage at one level, the next one opens (up
-- to 5). Creates home_stage_danger for the best level each character cleared
-- in each stage, and adds a column with a default to
-- game_stage_open_run for the level of a run in progress. Nothing that exists
-- changes value, and running this file twice is safe.
create table if not exists home_stage_danger (
  player_id bigint not null references home_player(id) on delete cascade,
  stage_id varchar(64) not null references game_stage(id) on delete cascade,
  best_cleared smallint not null check (best_cleared between 0 and 20),
  updated_at timestamptz not null default now(),
  primary key (player_id, stage_id)
);

alter table game_stage_open_run add column if not exists danger smallint not null default 0;
