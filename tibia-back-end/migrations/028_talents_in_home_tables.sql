-- 028: the game's save stops being one block of JSON (game_player_state).
-- Level, experience and vocation are in home_player, the bag and gear in
-- home_inventoryitem and home_equipmentitem, the gold in home_player.balance.
-- What was left moves now:
-- * home_player_talent (new): the talents each character took, in order.
-- * home_spellsplayer (already there): spells a save had unlocked.
-- The server checks talents against the tree and the level every time it reads
-- or writes them. game_player_state stays as it is, unused, until a later
-- migration.
set local lock_timeout = '10s';

create table if not exists home_player_talent (
  player_id   bigint      not null references home_player(id) on delete cascade,
  talent_key  varchar(64) not null references home_talent_node(game_key),
  game_order  smallint    not null,
  created_at  timestamptz not null default now(),
  primary key (player_id, talent_key)
);

lock table game_player_state in share mode;

-- The class block of the character's own vocation in each save.
create temp table saved_class on commit drop as
select s.player_id, coalesce(s.state->'player'->'classes', s.state->'classes')->lower(v.name) as data
  from game_player_state s
  join home_player p on p.id = s.player_id
  join home_vocation v on v.id = p.vocation_id;

insert into home_player_talent (player_id, talent_key, game_order)
select c.player_id, n.game_key, min(t.ord)::smallint
  from saved_class c
 cross join lateral jsonb_array_elements_text(
   case when jsonb_typeof(c.data->'spent_talents') = 'array' then c.data->'spent_talents' else '[]'::jsonb end)
   with ordinality as t(key, ord)
  join home_talent_node n on n.game_key = t.key
 group by c.player_id, n.game_key
on conflict (player_id, talent_key) do nothing;

insert into home_spellsplayer (status, player_id, spell_id)
select true, c.player_id, sp.id
  from saved_class c
 cross join lateral (select distinct jsonb_array_elements_text(
   case when jsonb_typeof(c.data->'unlocked_spells') = 'array' then c.data->'unlocked_spells' else '[]'::jsonb end) as name) t
  join home_spells sp on sp.name = t.name
 where not exists (select 1 from home_spellsplayer x where x.player_id = c.player_id and x.spell_id = sp.id);
