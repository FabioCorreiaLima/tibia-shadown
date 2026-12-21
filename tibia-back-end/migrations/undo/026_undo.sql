-- Undo 026: takes the gems (balances and history, with what happened since)
-- back to game_gem_wallet and game_gem_ledger and removes the new columns.
-- Gems are now one balance per account, so all of it goes to the account's
-- oldest character; the coins the account had before 026 go back to coins.
-- Password codes still open are lost; the player asks for another.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 026 back at the same time. Then:
--   delete from api_schema_migrations where name = '026_gems_and_reset_code_in_home.sql';
create temp table acc on commit drop as
select a.id, min(p.id) as player_id, a.coins,
       least(a.coins, coalesce(sum(l.amount), 0)) as site_coins
  from home_account a join home_player p on p.account_id = a.id
  left join home_gold_ledger l on l.player_id = p.id and l.currency = 'gems' and l.reason = 'site_coins'
 group by a.id, a.coins;
update game_gem_wallet set balance = 0, updated_at = now();
insert into game_gem_wallet (player_id, balance)
select player_id, coins - site_coins from acc
on conflict (player_id) do update set balance = excluded.balance, updated_at = now();
update home_account a set coins = acc.site_coins from acc where acc.id = a.id;

delete from game_gem_ledger;
insert into game_gem_ledger (player_id, amount, reason, ref, balance_after, created_at)
select player_id, amount, reason, ref, balance_after, created_at
  from home_gold_ledger where currency = 'gems' and reason <> 'site_coins' order by id;
delete from home_gold_ledger where currency = 'gems';

drop index if exists home_gold_ledger_once;
drop index if exists home_gold_ledger_player;
alter table home_gold_ledger drop column if exists currency;
create unique index home_gold_ledger_once on home_gold_ledger (player_id, reason, ref) where ref is not null;
create index home_gold_ledger_player on home_gold_ledger (player_id, created_at);

alter table home_customuser drop column if exists reset_code_id, drop column if exists reset_code_hash,
  drop column if exists reset_expires_at, drop column if exists reset_attempts;
