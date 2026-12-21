-- Undo 028: writes the talents of today back into each save in
-- game_player_state and drops home_player_talent. Spells copied to
-- home_spellsplayer stay (they are the site's own table and match the saves).
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 028 back at the same time. Then:
--   delete from api_schema_migrations where name = '028_talents_in_home_tables.sql';
create temp table today on commit drop as
select p.id as player_id, lower(v.name) as class,
       jsonb_build_object('level', p.level, 'xp', p.experience, 'unlocked', true, 'unlocked_spells', '[]'::jsonb) as fresh,
       coalesce((select jsonb_agg(t.talent_key order by t.game_order) from home_player_talent t where t.player_id = p.id), '[]'::jsonb) as talents
  from home_player p join home_vocation v on v.id = p.vocation_id;

-- A character made after 028 gets a save only if it has talents to keep.
insert into game_player_state (player_id, state, updated_at)
select player_id, jsonb_build_object('player', jsonb_build_object('current_class', class, 'classes', '{}'::jsonb)), now()
  from today where talents <> '[]'::jsonb
   and not exists (select 1 from game_player_state s where s.player_id = today.player_id);

update game_player_state s
   set state = jsonb_set(s.state, array['player', 'classes', t.class],
         coalesce(s.state->'player'->'classes'->t.class, t.fresh) || jsonb_build_object('spent_talents', t.talents))
  from today t
 where t.player_id = s.player_id and jsonb_typeof(s.state->'player'->'classes') = 'object';

drop table home_player_talent;
