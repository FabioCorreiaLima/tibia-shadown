-- Undo 057: the kills counted by the bestiary are lost, and the gems still on
-- sale go back to who put them there, written down like the game does.
-- Run by hand only, in one transaction (psql -1), and put the server version from
-- before 057 back at the same time. Then:
--   delete from api_schema_migrations where name = '057_bestiary_and_gem_exchange.sql';
with back as (
  select p.account_id, o.seller_id, o.id, o.gems from home_gem_offer o join home_player p on p.id = o.seller_id
), paid as (
  update home_account a set coins = a.coins + b.gems from (select account_id, sum(gems) as gems from back group by 1) b
   where a.id = b.account_id returning a.id, a.coins
)
insert into home_gold_ledger (player_id, currency, reason, ref, amount, balance_after)
select b.seller_id, 'gems', 'exchange_back', b.id::text, b.gems, p.coins from back b join paid p on p.id = b.account_id;
drop table home_gem_offer;
drop table home_monster_kills;
alter table home_player drop column stamina_potion_day;
