-- 059: training points not used yet. What they raise was already in the site's
-- table: home_player.skill_attack and skill_defense (10 for everyone).
set local lock_timeout = '10s';
alter table home_player add column if not exists training_points int;
