-- 019: gold lives on the server. home_player.balance (already there, 0 for
-- everyone) becomes each character's gold, and the new home_gold_ledger keeps
-- every change, like game_gem_ledger does for gems. The gold each character
-- had in the game's save (in the hand and in the bank) is copied once.
-- The player market gets a currency column: an offer is priced in gold or in
-- gems; offers made before this stay in gems.
create table if not exists home_gold_ledger (
  id            bigserial primary key,
  player_id     bigint not null references home_player(id) on delete cascade,
  amount        bigint not null,
  reason        varchar(32) not null,
  ref           varchar(96),
  balance_after bigint not null,
  created_at    timestamptz not null default now()
);
create unique index if not exists home_gold_ledger_once on home_gold_ledger (player_id, reason, ref) where ref is not null;
create index if not exists home_gold_ledger_player on home_gold_ledger (player_id, created_at);

alter table home_marketitem add column if not exists currency varchar(8) not null default 'gems';
alter table home_markettransactionlog add column if not exists currency varchar(8) not null default 'gems';

-- One-time copy of the gold kept in each save. The ledger's unique ref makes
-- a second run of this block do nothing.
with saved as (
  select s.player_id,
         floor(coalesce(nullif(s.state->'player'->>'meta_upgrade_currency', '')::numeric, 0))::bigint
       + floor(coalesce(nullif(s.state->'player'->'inventory'->>'bank_gold', '')::numeric, 0))::bigint as gold
    from game_player_state s
),
moved as (
  insert into home_gold_ledger (player_id, amount, reason, ref, balance_after)
  select p.id, sv.gold, 'from_save', 'migration-019', p.balance + sv.gold
    from saved sv join home_player p on p.id = sv.player_id
   where sv.gold > 0
  on conflict (player_id, reason, ref) where ref is not null do nothing
  returning player_id, amount
)
update home_player p set balance = p.balance + m.amount from moved m where p.id = m.player_id;
