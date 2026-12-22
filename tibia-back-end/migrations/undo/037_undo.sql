-- Undo 037: the gold in the bank goes back to each character and the keys leave
-- the bags and the market. The keys' rows stay in home_item, switched off,
-- because the market's history may point to them.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 037 back at the same time. Then:
--   delete from api_schema_migrations where name = '037_bank_and_chest_keys.sql';
insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after)
select id, 'gold', bank_gold, 'bank_withdraw', 'undo-037:' || extract(epoch from now())::bigint, balance + bank_gold from home_player where bank_gold > 0;
update home_player set balance = balance + bank_gold where bank_gold > 0;
alter table home_player drop column if exists bank_gold;
alter table home_player drop column if exists bank_interest_day;

create temp table chest_keys on commit drop as
  select id from home_item where game_key in ('chave_de_bronze', 'chave_de_prata', 'chave_de_ouro');
delete from home_favoriteinventoryitem where inventory_slot_id in (
  select id from home_inventoryitem where item_id in (select id from chest_keys));
delete from home_inventoryitem where item_id in (select id from chest_keys);
delete from home_marketitem where item_id in (select id from chest_keys);
update home_item set status = false where id in (select id from chest_keys);
update home_content_version set version = version + 1, updated_at = now() where id = 1;
