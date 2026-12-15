-- Sign-up with a first character, and stage runs that survive a server restart.
-- Safe to run twice. Only one site table is touched, and only by adding rows:
-- the four game vocations are added to home_vocation if a vocation with that
-- name doesn't exist yet. No site table or column is created, changed or dropped.

insert into home_vocation (name, description)
select v.name, v.description
  from (values
    ('Knight',   'Mestre do combate corpo a corpo e das armas brancas.'),
    ('Paladin',  'Arqueiro sagrado que luta de longe.'),
    ('Sorcerer', 'Mestre da magia de ataque.'),
    ('Druid',    'Curandeiro que usa a força da natureza.')
  ) as v(name, description)
 where not exists (select 1 from home_vocation h where lower(h.name) = lower(v.name));

-- A stage run the server is timing, from the moment the stage opens until the
-- game says how it ended. Kept here, not in memory, so a restart of the server
-- (Render's free plan sleeps when idle) doesn't lose a run in progress.
create table if not exists game_stage_open_run (
  id          uuid        primary key,
  player_id   bigint      not null references home_player(id) on delete cascade,
  stage_id    varchar(64) not null references game_stage(id) on delete cascade,
  started_at  timestamptz not null
);

create index if not exists game_stage_open_run_player_idx on game_stage_open_run (player_id);
