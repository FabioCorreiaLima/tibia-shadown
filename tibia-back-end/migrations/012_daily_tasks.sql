-- Daily tasks: three tasks a day per character, drawn by the API and paid in
-- gems. Only creates two new home_* tables and seeds the tasks; nothing that
-- exists changes, and running this file twice is safe.
create table if not exists home_daily_task (
  game_key varchar(32) primary key,
  game_order smallint not null default 0,
  title varchar(80) not null,
  description text not null,
  kind varchar(16) not null check (kind in ('kills', 'clears', 'runs')),
  target int not null check (target > 0),
  min_level int not null default 1 check (min_level >= 1),
  reward_gems int not null check (reward_gems >= 0),
  active boolean not null default true
);

create table if not exists home_daily_task_progress (
  player_id bigint not null references home_player(id) on delete cascade,
  day date not null,
  task_key varchar(32) not null references home_daily_task(game_key),
  slot smallint not null,
  progress int not null default 0 check (progress >= 0),
  claimed_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (player_id, day, task_key)
);
create index if not exists home_daily_task_progress_day_idx on home_daily_task_progress (day);

insert into home_daily_task (game_key, game_order, title, description, kind, target, min_level, reward_gems) values
  ('hunt_50', 1, 'Caça do dia', 'Derrote 50 monstros em qualquer fase.', 'kills', 50, 1, 5),
  ('hunt_150', 2, 'Caçador experiente', 'Derrote 150 monstros em qualquer fase.', 'kills', 150, 20, 10),
  ('hunt_400', 3, 'Limpeza da região', 'Derrote 400 monstros em qualquer fase.', 'kills', 400, 50, 15),
  ('clear_1', 4, 'Primeira vitória', 'Vença o chefe de uma fase.', 'clears', 1, 1, 5),
  ('clear_3', 5, 'Três vitórias', 'Vença o chefe de fases três vezes.', 'clears', 3, 10, 12),
  ('clear_5', 6, 'Campeão do dia', 'Vença o chefe de fases cinco vezes.', 'clears', 5, 40, 18),
  ('runs_2', 7, 'Explorador', 'Termine duas caçadas, vencendo ou não.', 'runs', 2, 1, 4),
  ('runs_5', 8, 'Persistente', 'Termine cinco caçadas, vencendo ou não.', 'runs', 5, 15, 8)
on conflict (game_key) do nothing;
