-- 020: enchantments go on one item (a weapon or the body armor) and need materials.
-- Adds 6 material items to home_item. Where each one drops goes in the site's own
-- column dropa_de (stage keys, comma separated). home_enchantment gets the item
-- the enchantment is on. No existing row changes.
-- Undo: migrations/undo/020_undo.sql.

alter table home_enchantment add column if not exists item_key varchar(64);

insert into home_item (
  game_key, game_order, name, item_type, friendly_type_name, description,
  level_to_use, level_to_do, price_to_sell, price_to_buy, dropa_de,
  equipment_weapon_onehand, rarity, stackable, max_stack, updated_at, status
)
select v.*, now(), true from (values
  ('brasa_eterna', 107, 'Brasa Eterna', 'material', 'Material', 'Um carvão que nunca apaga. A maga Selene usa para encantar armas.', 1, 1, 12, 0, 'lich_inferno,forja_vulcanica,campo_de_cinzas', true, 'uncommon', true, 50),
  ('presa_afiada', 108, 'Presa Afiada', 'material', 'Material', 'Dente de fera, ainda cortante. Serve para encantar armas.', 1, 1, 8, 0, 'dark_forest,bosque_dos_cogumelos,oasis_das_dunas', true, 'common', true, 50),
  ('fragmento_de_granito', 109, 'Fragmento de Granito', 'material', 'Material', 'Pedra dura das minas e ruínas. Serve para encantar armaduras.', 1, 1, 10, 0, 'ancient_ruins,mina_abandonada,salao_das_estatuas', true, 'common', true, 50),
  ('cristal_do_eco', 110, 'Cristal do Eco', 'material', 'Material', 'Cristal que repete qualquer som. Serve para encantar armaduras.', 1, 1, 14, 0, 'ice_caverns,caverna_de_cristal,cidadela_celeste', true, 'uncommon', true, 50),
  ('seiva_rubra', 111, 'Seiva Rubra', 'material', 'Material', 'Seiva grossa e vermelha de plantas do pântano. Serve para encantar armaduras.', 1, 1, 10, 0, 'poison_swamp,porto_naufragado', true, 'common', true, 50),
  ('po_de_osso_bento', 112, 'Pó de Osso Bento', 'material', 'Material', 'Ossos antigos moídos com água benta. Serve para encantar armaduras.', 1, 1, 14, 0, 'forgotten_crypt,praca_da_capela,nave_da_catedral,claustro_dos_monges,catedral_profanada', true, 'uncommon', true, 50)
) as v(game_key, game_order, name, item_type, friendly_type_name, description,
       level_to_use, level_to_do, price_to_sell, price_to_buy, dropa_de,
       equipment_weapon_onehand, rarity, stackable, max_stack)
where not exists (select 1 from home_item i where i.game_key = v.game_key);

insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
