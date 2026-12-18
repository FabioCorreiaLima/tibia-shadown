-- Undo 019: takes the market currency columns and the gold ledger away and
-- puts home_player.balance back to 0 (the games' saves still hold their old gold).
alter table home_markettransactionlog drop column if exists currency;
alter table home_marketitem drop column if exists currency;
drop table if exists home_gold_ledger;
update home_player set balance = 0;
