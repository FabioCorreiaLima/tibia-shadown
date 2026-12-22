-- Undo 033: the shops and the two bosses go back to what they had.
-- Run by hand only, in one transaction (psql -1), and put the server version
-- from before 033 back at the same time: the newer one reads any_level. Then:
--   delete from api_schema_migrations where name = '033_every_item_has_a_source.sql';
delete from home_monsterloot where any_level;
alter table home_monsterloot drop column if exists any_level;
create temp table new_stock (merchant text, item text) on commit drop;
insert into new_stock values
  ('general', 'tocha_acesa'), ('general', 'espelho_lunar'), ('general', 'ocarina_escaravelho'), ('general', 'trompa_de_concha'),
  ('general', 'violino_osseo'), ('general', 'capturador_de_sol'), ('general', 'anel_da_natureza'),
  ('smith', 'espada_hyliana'), ('smith', 'armadura_de_dragao'), ('smith', 'calcas_verdes'), ('smith', 'calcas_vermelhas'),
  ('smith', 'calcas_de_dragao'), ('smith', 'botas_de_escamas_de_dragao'), ('smith', 'capacete_de_terra'), ('smith', 'chapeu_de_dragao'),
  ('smith', 'capacete_de_dragao'), ('smith', 'escudo_de_dragao'), ('smith', 'escudo_de_escamas_de_dragao'), ('smith', 'manto_da_terra'),
  ('smith', 'presa_dilacerante'), ('smith', 'machado_de_ferro'), ('smith', 'calcas_demoniacas'), ('smith', 'calcas_douradas'),
  ('magic', 'cajado_de_gelo'), ('magic', 'varinha_do_dragao'), ('magic', 'livro_da_alma'), ('magic', 'anel_da_natureza');
update home_npcitemssells x set itens = x.itens - (select array_agg(s.item) from new_stock s where s.merchant = npc.game_key)
  from home_npc npc
 where npc.id = x.npc_id and npc.game_key in (select merchant from new_stock);
update home_content_version set version = version + 1, updated_at = now() where id = 1;
