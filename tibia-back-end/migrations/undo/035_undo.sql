-- Undo 035: items go back to the durability of 008, by rarity, and the wear of
-- each character is lost. Enchantments still with uses get 6 hours.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 035 back at the same time. Then:
--   delete from api_schema_migrations where name = '035_forty_uses.sql';
update home_item set max_durability = case rarity
    when 'uncommon' then 150 when 'rare' then 200 when 'epic' then 300 when 'legendary' then 400 else 100 end
 where max_durability is not null;
update home_enchantment set expires_at = now() + interval '6 hours' where uses_left > 0;
alter table home_enchantment drop column if exists uses_left;
drop table if exists home_equipmentwear;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
