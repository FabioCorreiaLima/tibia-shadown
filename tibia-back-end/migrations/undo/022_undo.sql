-- Undo 022: back to no outfits. Characters wearing one go back to the
-- adventurer's outfit (outfit_name was empty for all before 022); the gems
-- spent stay in game_gem_ledger.
update home_player set outfit_name = '' where outfit_name in (select game_key from home_outfit);
drop table if exists home_player_outfit;
drop table if exists home_outfit;
