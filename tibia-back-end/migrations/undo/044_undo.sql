-- Undo 044: removes the four outfits (whoever wears one goes back to the
-- adventurer's; the gems paid stay in home_gold_ledger) and the vocation column.
-- Run by hand only, in one transaction (psql -1), and put the game from before
-- 044 back at the same time. Then:
--   delete from api_schema_migrations where name = '044_drawn_outfits.sql';
update home_player set outfit_name = ''
 where outfit_name in (select game_key from home_outfit where vocation is not null);
delete from home_player_outfit where outfit_key in (select game_key from home_outfit where vocation is not null);
delete from home_outfit where vocation is not null;
alter table home_outfit drop column vocation;
