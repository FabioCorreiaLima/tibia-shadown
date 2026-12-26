-- Undo 062: the notes of the game leave; the ones of the old site stay.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '062_update_notes.sql';
delete from home_updatelog where update_type = 'game';
