-- 017: forge. How far each character forged each item (rules in src/modules/forge).
-- New table only; the gems of each try go to game_gem_ledger with reason "forge".
create table if not exists home_forge_upgrade (
  player_id  bigint not null references home_player(id) on delete cascade,
  item_key   varchar(64) not null,
  tier       smallint not null default 0 check (tier between 0 and 5),
  updated_at timestamptz not null default now(),
  primary key (player_id, item_key)
);
