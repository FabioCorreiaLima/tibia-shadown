-- Undo 060: the missions leave. The prizes already paid stay with who won them.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '060_story_missions.sql';
delete from home_quest_rewards where quest_id in (select id from home_quest where game_key is not null);
delete from home_quest where game_key is not null;
delete from home_npc n where n.name = 'Mestra Iara' and n.npc_type = 'quest'
  and not exists (select 1 from home_quest q where q.npc_id = n.id);
-- The links of the site are checked at the end of the transaction, and a table with checks waiting can't change.
set constraints all immediate;
drop index if exists home_quest_game_key_idx;
alter table home_quest_rewards drop column if exists quantity;
alter table home_quest
  drop column if exists game_key, drop column if exists game_order, drop column if exists kind, drop column if exists target_key,
  drop column if exists target_amount, drop column if exists gold_reward, drop column if exists training_reward;
