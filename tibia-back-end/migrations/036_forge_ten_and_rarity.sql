-- 036: the forge goes up to +10 (it was +5), and an item at +10 can gain a rarity,
-- up to legendary (src/modules/forge/forge-rules.ts). Only home_forge_upgrade
-- changes, a table of the game (017); what was forged stays as it is.
alter table home_forge_upgrade drop constraint if exists home_forge_upgrade_tier_check;
alter table home_forge_upgrade add constraint home_forge_upgrade_tier_check check (tier between 0 and 10);

-- Rarities gained over the item's own. Empty means none.
alter table home_forge_upgrade add column if not exists rarities_gained smallint check (rarities_gained between 0 and 4);
