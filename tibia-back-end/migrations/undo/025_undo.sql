-- Undo of 025 (items of the item sheet).
-- 025 swaps the items characters have for new ones and removes 105 old items, so it
-- can't be reversed row by row. To go back, restore production from the Neon backup branch
-- taken right before 025 went live (backup-antes-migracao-025-<date>), then remove
-- '025_items_from_sheet.sql' from api_schema_migrations and the file from migrations/.
select 1;
