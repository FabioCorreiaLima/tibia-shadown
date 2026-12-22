-- Undo 042: the attack and defense of the item sheet again.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '042_balance_first_weapons.sql';
update home_item i
   set equipment_attack = v.new_attack, updated_at = now()
  from (values
    ('espada_basica', 20, 10),
    ('maca', 20, 16),
    ('espada_de_espinho', 21, 24),
    ('flecha_basica', 24, 25),
    ('virote_basico', 24, 30),
    ('varinha_basica', 22, 5),
    ('varinha_da_alma', 28, 12),
    ('varinha_magica_nobre', 33, 28),
    ('varinha_do_dragao', 39, 38),
    ('varinha_do_trovao', 51, 43),
    ('cajado_basico', 22, 4),
    ('cajado_da_alma', 28, 9),
    ('cajado_magico_nobre', 32, 23),
    ('cajado_de_gelo', 39, 33),
    ('cajado_necrotico', 49, 43),
    ('cajado_tempestade_de_gelo', 56, 53)
  ) as v(game_key, old_attack, new_attack)
 where i.game_key = v.game_key and i.equipment_attack = v.old_attack;

update home_item
   set equipment_defense = 23, updated_at = now()
 where game_key = 'espada_de_espinho' and equipment_defense = 13;

-- The game downloads the items again.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
