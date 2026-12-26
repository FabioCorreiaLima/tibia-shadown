-- 057: what the bestiary, the gems on sale and the stamina potion need. Almost
-- everything was already in the site's tables: the kills go to home_monsterkillcount,
-- the prizes and the VIP's price to home_gold_ledger, the VIP to home_account.vip_time
-- and the gems on sale to home_marketitem. No new table, and no row changes.
set local lock_timeout = '10s';

-- One stamina potion a day: the site only kept how many were drunk.
alter table home_playerpotionusage add column if not exists last_used_day date;

-- What a gem on sale is in home_marketitem. Switched off, so it is in no shop, loot or bag.
insert into home_item (
  game_key, name, item_type, friendly_type_name, description, level_to_use, level_to_do,
  price_to_sell, price_to_buy, equipment_weapon_onehand, stackable, updated_at, status
)
select 'gem', 'Gema', 'currency', 'Moeda', 'Só para as ofertas de gemas do mercado (home_marketitem).', 1, 1, 0, 0, true, true, now(), false
 where not exists (select 1 from home_item where game_key = 'gem');
