-- Gems: the game's second currency. New game tables only; no site table is
-- created, changed or dropped. The server alone adds or takes gems, so the
-- game can't give itself any.
create table if not exists game_gem_wallet (
  player_id   bigint      primary key references home_player(id) on delete cascade,
  balance     int         not null default 0 check (balance >= 0),
  updated_at  timestamptz not null default now()
);

-- Every change to a wallet, newest last. `ref` keeps one-time rewards and
-- one revive per stage run from happening twice.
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
