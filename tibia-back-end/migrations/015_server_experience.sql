-- 015: the server grows level and experience from finished runs.
--
-- Until now no run gave experience on the server, so home_player.level and
-- home_player.experience stayed at 1 and 0 while the game save kept the real
-- level. This copies the save's level once, only where it is higher, capped at
-- level 200 and at the experience that level can hold. No table or column is
-- created or changed; from here on only the server raises these values.
update home_player p
set level = s.lvl,
    experience = least(s.xp, s.lvl * 5 - 1)
from (
  select player_id,
         least(greatest(floor((state->'player'->'stats'->>'level')::numeric), 1), 200)::int as lvl,
         greatest(floor(coalesce((state->'player'->'stats'->>'xp')::numeric, 0)), 0)::bigint as xp
  from game_player_state
  where jsonb_typeof(state->'player'->'stats'->'level') = 'number'
    and (jsonb_typeof(state->'player'->'stats'->'xp') = 'number' or state->'player'->'stats'->'xp' is null)
) s
where p.id = s.player_id
  and (s.lvl > p.level or (s.lvl = p.level and least(s.xp, s.lvl * 5 - 1) > p.experience));
