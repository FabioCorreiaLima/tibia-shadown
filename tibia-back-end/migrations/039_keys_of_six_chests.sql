-- 039: three more keys, so there are six chests, one for each range of item levels
-- (src/modules/chests has what each chest gives). Only adds items; the keys of
-- bronze, silver and gold stay as they are and now open better chests.
insert into home_item (
  game_key, game_order, name, item_type, friendly_type_name, description,
  level_to_use, level_to_do, price_to_sell, price_to_buy,
  equipment_weapon_onehand, rarity, stackable, max_stack, updated_at, status
)
select v.*, now(), true from (values
  ('chave_de_madeira', 330, 'Chave de Madeira', 'key', 'Chave', 'Abre um baú de madeira com a Banqueira Odete.', 1, 1, 3, 0, true, 'common', true, 50),
  ('chave_de_ferro', 331, 'Chave de Ferro', 'key', 'Chave', 'Abre um baú de ferro com a Banqueira Odete.', 1, 1, 5, 0, true, 'common', true, 50),
  ('chave_de_platina', 332, 'Chave de Platina', 'key', 'Chave', 'Abre um baú de platina com a Banqueira Odete.', 1, 1, 300, 0, true, 'legendary', true, 50)
) as v(game_key, game_order, name, item_type, friendly_type_name, description,
       level_to_use, level_to_do, price_to_sell, price_to_buy,
       equipment_weapon_onehand, rarity, stackable, max_stack)
where not exists (select 1 from home_item i where i.game_key = v.game_key);

-- Switched on again after an undo, which only switches them off.
update home_item set status = true where game_key in ('chave_de_madeira', 'chave_de_ferro', 'chave_de_platina') and not status;

-- The game downloads the items again.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
