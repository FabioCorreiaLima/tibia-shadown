-- Undo 059: the points not used are lost and the skills go back to where every character begins.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '059_training_points.sql';
update home_player set skill_attack = 10, skill_defense = 10 where training_points is not null;
alter table home_player drop column if exists training_points;
