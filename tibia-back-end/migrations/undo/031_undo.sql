-- Undo 031: removes the four stages, their bosses, the six monsters and their
-- lists. It stops if someone has already played one of the stages, because the
-- finished runs point to them; hide a stage with status = false in that case.
-- Items the older monsters got for the new stages' levels stay in their lists:
-- the level of a stage keeps them from falling where they should not.
-- Run by hand only, in one transaction (psql -1), and put the server and game
-- from before 031 back at the same time. Then:
--   delete from api_schema_migrations where name = '031_pack_stages.sql';
do $$
begin
  if exists (select 1 from home_pvecombatlog g join home_location l on l.id = g.location_id where l.game_key in ('bosque_das_ruinas', 'templo_em_ruinas', 'terra_dos_mortos', 'terra_amaldicoada')) then
    raise exception '031 undo: there are finished runs in the new stages';
  end if;
end $$;
delete from home_activepvecombat a using home_monster m where m.id = a.monster_id and m.game_key in ('cultist', 'cursedcultist', 'darkmage', 'skeletonmage', 'vampire', 'vampirenoble', 'crimson_archmage', 'temple_prophet', 'vampire_lord', 'flesh_warlock');
delete from home_monsterloot x using home_monster m where m.id = x.monster_id and m.game_key in ('cultist', 'cursedcultist', 'darkmage', 'skeletonmage', 'vampire', 'vampirenoble', 'crimson_archmage', 'temple_prophet', 'vampire_lord', 'flesh_warlock');
delete from home_locationmonster lm using home_location l where l.id = lm.location_id and l.game_key in ('bosque_das_ruinas', 'templo_em_ruinas', 'terra_dos_mortos', 'terra_amaldicoada');
delete from home_locationmonster lm using home_monster m where m.id = lm.monster_id and m.game_key in ('cultist', 'cursedcultist', 'darkmage', 'skeletonmage', 'vampire', 'vampirenoble', 'crimson_archmage', 'temple_prophet', 'vampire_lord', 'flesh_warlock');
delete from home_monster where game_key in ('cultist', 'cursedcultist', 'darkmage', 'skeletonmage', 'vampire', 'vampirenoble', 'crimson_archmage', 'temple_prophet', 'vampire_lord', 'flesh_warlock');
delete from home_location where game_key in ('bosque_das_ruinas', 'templo_em_ruinas', 'terra_dos_mortos', 'terra_amaldicoada');
