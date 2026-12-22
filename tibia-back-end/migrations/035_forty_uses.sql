-- 035: worn equipment and enchantments last 40 uses. Each finished hunt and each
-- invasion spends one use of what the character wears; at 0 the item must be
-- repaired by the smith (src/modules/wear). Items and enchantments count apart: an
-- enchantment outlives the item breaking and only leaves its slot at its own 0.
-- home_item.max_durability came with 008 and was not used yet; items without it
-- (rings, amulets, backpacks, ammunition, consumables) never wear.
create table if not exists home_equipmentwear (
  player_id  bigint not null references home_player(id) on delete cascade,
  item_key   varchar(64) not null,
  uses_left  integer not null check (uses_left >= 0),
  updated_at timestamptz not null default now(),
  primary key (player_id, item_key)
);

update home_item set max_durability = 40 where max_durability is not null;

-- Enchantments count uses instead of hours. The ones still running get all 40.
alter table home_enchantment add column if not exists uses_left integer;
update home_enchantment set uses_left = 40 where expires_at > now() and uses_left is null;

-- The game downloads the items again.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
