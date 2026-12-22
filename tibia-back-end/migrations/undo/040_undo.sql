-- Undo 040: only the indexes it made (all named api_*) go away; no data changes.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '040_indexes_and_unique_names.sql';
do $$
declare
  made record;
begin
  for made in select indexname from pg_indexes where schemaname = current_schema() and indexname like 'api\_home\_%' loop
    execute format('drop index %I', made.indexname);
  end loop;
end $$;
