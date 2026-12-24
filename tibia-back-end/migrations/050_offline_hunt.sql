-- 050: hunting offline. The open session of home_idle_training also says which
-- stage the character hunts in; empty means training, as before. One session
-- per character, so nobody trains and hunts at once. Only a nullable column in
-- a table the game created (016); nothing the site has changes.
alter table home_idle_training add column if not exists stage_key varchar(64);
