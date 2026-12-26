-- Undo 057: the gems still on sale go back to who put them there, written down
-- like the game does. The kills stay in home_monsterkillcount, and the item 'gem'
-- stays switched off, because the sales log may point at it.
-- Run by hand only, in one transaction (psql -1), and put the server version from
-- before 057 back at the same time. Then:
--   delete from api_schema_migrations where name = '057_gem_and_potion_day.sql';
with back as (
  delete from home_marketitem o using home_player p, home_item i
   where p.id = o.seller_id and i.id = o.item_id and i.game_key = 'gem'
  returning p.account_id, o.seller_id, o.id, o.quantity as gems
), paid as (
  update home_account a set coins = a.coins + b.gems from (select account_id, sum(gems)::int as gems from back group by 1) b
   where a.id = b.account_id returning a.id, a.coins
)
insert into home_gold_ledger (player_id, currency, reason, ref, amount, balance_after)
select b.seller_id, 'gems', 'exchange_back', b.id::text, b.gems, p.coins from back b join paid p on p.id = b.account_id;
alter table home_playerpotionusage drop column if exists last_used_day;
