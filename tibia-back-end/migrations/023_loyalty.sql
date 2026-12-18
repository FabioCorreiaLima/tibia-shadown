-- 023: loyalty (fidelidade). One row for each game day (Brasília time) on
-- which a character of the account played: entered the online town or
-- finished a stage. The days add up to the loyalty level (rules in
-- src/modules/loyalty). New table only.
create table if not exists home_loyalty_day (
  account_id bigint not null references home_account(id) on delete cascade,
  day        date not null,
  primary key (account_id, day)
);

-- Days already played count: each day with a finished stage run.
insert into home_loyalty_day (account_id, day)
select distinct p.account_id, (r.finished_at at time zone 'America/Sao_Paulo')::date
from game_stage_run r
join home_player p on p.id = r.player_id
where p.account_id is not null
on conflict do nothing;
