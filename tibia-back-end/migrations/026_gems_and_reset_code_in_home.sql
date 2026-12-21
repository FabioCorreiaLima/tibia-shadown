-- 026: gems and the "Esqueci a senha" code move to the home_* tables that
-- already hold the character and the login.
-- * home_account.coins (already there) becomes the gems of the account, shared
--   by its characters. Coins an account already had are kept and added up.
-- * home_gold_ledger.currency: one history for gold and gems; every row that
--   exists is gold.
-- * home_customuser.reset_*: the one open code of each user (only its hash).
-- The balances and the gem history are copied and compared; if one does not
-- match, everything is rolled back. game_gem_wallet, game_gem_ledger and
-- game_password_reset stay as they are, unused, until a later migration.
set local lock_timeout = '10s';

alter table home_gold_ledger add column if not exists currency varchar(8) not null default 'gold';
alter table home_customuser add column if not exists reset_code_id uuid;
alter table home_customuser add column if not exists reset_code_hash char(64);
alter table home_customuser add column if not exists reset_expires_at timestamptz;
alter table home_customuser add column if not exists reset_attempts integer;

-- The same reason and ref may now happen once in gold and once in gems
-- (a market purchase, a raid prize).
drop index if exists home_gold_ledger_once;
create unique index home_gold_ledger_once on home_gold_ledger (player_id, currency, reason, ref) where ref is not null;
drop index if exists home_gold_ledger_player;
create index home_gold_ledger_player on home_gold_ledger (player_id, currency, created_at);

-- No gem may be earned or spent between the copy and the check.
lock table game_gem_wallet, game_gem_ledger in share mode;
create temp table coins_before on commit drop as select id, coins from home_account;

update home_account a set coins = a.coins + w.total
  from (select p.account_id, sum(g.balance) as total
          from game_gem_wallet g join home_player p on p.id = g.player_id group by p.account_id) w
 where w.account_id = a.id;

insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after, created_at)
select player_id, 'gems', amount, reason, ref, balance_after, created_at
  from game_gem_ledger
 where not exists (select 1 from home_gold_ledger where currency = 'gems')
 order by id;

do $$
begin
  if (select coalesce(sum(coins), 0) from home_account)
     <> (select coalesce(sum(coins), 0) from coins_before) + (select coalesce(sum(balance), 0) from game_gem_wallet) then
    raise exception '026: a gem balance did not match after the copy';
  end if;
  if (select count(*) from home_gold_ledger where currency = 'gems') <> (select count(*) from game_gem_ledger) then
    raise exception '026: the gem history did not match after the copy';
  end if;
end $$;

-- Coins from the site, written down so the history explains the balance.
insert into home_gold_ledger (player_id, currency, amount, reason, ref, balance_after)
select min(p.id), 'gems', b.coins, 'site_coins', 'migration-026', a.coins
  from coins_before b join home_account a on a.id = b.id join home_player p on p.account_id = b.id
 where b.coins > 0 group by b.id, b.coins, a.coins;
