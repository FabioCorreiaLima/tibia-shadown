-- Indexes for the queries the game makes all the time, and names and e-mails
-- that can't repeat even with other capitals ("Ana" and "ana").
--
-- No column or row changes. The site's own tables may already have an index on
-- some of these columns, so each one is made only when it is missing. Ours are
-- named api_*, so the undo finds them.

do $$
declare
  want record;
  repeated bigint;
begin
  -- One column each: whose row it is, or what it points to.
  for want in select * from (values
    ('home_player', 'account_id'),
    ('home_inventoryitem', 'inventory_id'),
    ('home_equipmentitem', 'equipment_id'),
    ('home_favoriteinventoryitem', 'inventory_slot_id'),
    ('home_favoriteequipmentitem', 'equipment_slot_id'),
    -- Read each time a worn item is deleted, to make sure nothing points to it.
    ('home_equipment', 'ammo_id'), ('home_equipment', 'amulet_id'), ('home_equipment', 'armor_id'),
    ('home_equipment', 'backpack_id'), ('home_equipment', 'boots_id'), ('home_equipment', 'helmet_id'),
    ('home_equipment', 'leg_id'), ('home_equipment', 'ring_id'), ('home_equipment', 'shield_id'),
    ('home_equipment', 'weapon_id'),
    ('home_marketitem', 'seller_id'),
    ('home_marketitem', 'item_id'),
    ('home_activepvecombat', 'player_id'),
    ('home_guildmember', 'guild_id'),
    ('home_guildjoinrequest', 'guild_id'),
    ('home_locationmonster', 'location_id'),
    ('home_monsterloot', 'monster_id')
  ) as t(tbl, col) loop
    if not exists (
      select 1 from pg_index i
        join pg_attribute a on a.attrelid = i.indrelid and a.attnum = i.indkey[0]
       where i.indrelid = want.tbl::regclass and i.indpred is null and i.indisvalid and a.attname = want.col
    ) then
      execute format('create index %I on %I (%I)', 'api_' || want.tbl || '_' || want.col || '_idx', want.tbl, want.col);
    end if;
  end loop;

  -- The site compares capitals; the game doesn't. If a pair already exists nothing
  -- is renamed: the search still gets its index, and the API keeps refusing new ones.
  for want in select * from (values
    ('home_player', 'name'), ('home_customuser', 'email'), ('home_guild', 'name')
  ) as t(tbl, col) loop
    execute format('select count(*) from (select 1 from %I group by lower(%I) having count(*) > 1) r', want.tbl, want.col) into repeated;
    if repeated > 0 then
      raise warning '%.%: % value(s) repeat with other capitals; the index was made without the unique rule', want.tbl, want.col, repeated;
    end if;
    execute format('create %s index if not exists %I on %I (lower(%I))',
      case when repeated = 0 then 'unique' else '' end, 'api_' || want.tbl || '_lower_' || want.col || '_idx', want.tbl, want.col);
  end loop;
end $$;

-- The ranking, in its own order.
create index if not exists api_home_player_ranking_idx on home_player (level desc, experience desc, id);
-- The market, newest first.
create index if not exists api_home_marketitem_newest_idx on home_marketitem (created_at desc, id desc);
-- Duels: the season, and those of one character (the day's limit and the history).
create index if not exists api_home_pvpcombatlog_season_idx on home_pvpcombatlog (timestamp);
create index if not exists api_home_pvpcombatlog_attacker_idx on home_pvpcombatlog (attacker_id, timestamp desc);
create index if not exists api_home_pvpcombatlog_defender_idx on home_pvpcombatlog (defender_id, timestamp desc);
