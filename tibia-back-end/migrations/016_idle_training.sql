-- 016: idle training. One open session per character at most; ending it gives
-- experience by the hour (rules in src/modules/idle-training). New table only.
create table if not exists home_idle_training (
  player_id bigint primary key references home_player(id) on delete cascade,
  started_at timestamptz not null default now()
);
