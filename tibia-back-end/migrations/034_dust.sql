-- 034: dust, what a dismantled item leaves (home_item.dust says how much) and
-- the forge spends. Each character's balance; empty is 0. Every change is a line
-- of home_gold_ledger with currency 'dust'. Only adds a nullable column.
-- Locked items use the site's favourites (home_favoriteinventoryitem and
-- home_favoriteequipmentitem) and destroyed ones go to home_itemdestroylog;
-- those tables stay as they are.
alter table home_player add column if not exists dust bigint;
