-- Undo 036: items above +5 go back to +5 and lose the rarities they gained; the
-- gold and the dust spent on them don't come back.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 036 back at the same time. Then:
--   delete from api_schema_migrations where name = '036_forge_ten_and_rarity.sql';
update home_forge_upgrade set tier = 5 where tier > 5;
alter table home_forge_upgrade drop column if exists rarities_gained;
alter table home_forge_upgrade drop constraint if exists home_forge_upgrade_tier_check;
alter table home_forge_upgrade add constraint home_forge_upgrade_tier_check check (tier between 0 and 5);
