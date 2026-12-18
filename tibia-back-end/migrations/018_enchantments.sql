-- 018: enchantments. When each character's enchantment of each kind ends
-- (rules in src/modules/enchantments). New table only; the gems go to
-- game_gem_ledger with reason "enchantment".
create table if not exists home_enchantment (
  player_id  bigint not null references home_player(id) on delete cascade,
  kind       varchar(32) not null,
  expires_at timestamptz not null,
  primary key (player_id, kind)
);
