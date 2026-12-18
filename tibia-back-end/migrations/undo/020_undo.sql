-- Undoes 020_enchantment_materials.sql.
delete from home_item where game_key in
  ('brasa_eterna', 'presa_afiada', 'fragmento_de_granito', 'cristal_do_eco', 'seiva_rubra', 'po_de_osso_bento');
alter table home_enchantment drop column if exists item_key;
update home_content_version set version = version + 1, updated_at = now() where id = 1;
