-- 042: the attack of 16 weapons and ammo of levels 1 to 90. The wands and rods of
-- the first levels were so weak that sorcerers and druids lost nearly every duel,
-- and Espada de Espinho defended like a shield. Approved by Fabio on 2026-12-22.
-- A value that somebody already changed by hand stays as it is.
update home_item i
   set equipment_attack = v.new_attack, updated_at = now()
  from (values
    ('espada_basica', 10, 20),
    ('maca', 16, 20),
    ('espada_de_espinho', 24, 21),
    ('flecha_basica', 25, 24),
    ('virote_basico', 30, 24),
    ('varinha_basica', 5, 22),
    ('varinha_da_alma', 12, 28),
    ('varinha_magica_nobre', 28, 33),
    ('varinha_do_dragao', 38, 39),
    ('varinha_do_trovao', 43, 51),
    ('cajado_basico', 4, 22),
    ('cajado_da_alma', 9, 28),
    ('cajado_magico_nobre', 23, 32),
    ('cajado_de_gelo', 33, 39),
    ('cajado_necrotico', 43, 49),
    ('cajado_tempestade_de_gelo', 53, 56)
  ) as v(game_key, old_attack, new_attack)
 where i.game_key = v.game_key and i.equipment_attack = v.old_attack;

update home_item
   set equipment_defense = 13, updated_at = now()
 where game_key = 'espada_de_espinho' and equipment_defense = 23;

-- The game downloads the items again.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
