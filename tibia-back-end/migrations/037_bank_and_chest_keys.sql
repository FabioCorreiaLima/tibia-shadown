-- 037: the bank keeps gold and pays interest, and bosses leave keys of chests.
--   * two nullable columns in home_player: the gold in the bank (empty is 0) and
--     the last game day whose interest was paid (src/modules/bank);
--   * three items, the keys (src/modules/chests has what each chest gives).
-- Every change of the bank's gold is a line of home_gold_ledger with currency
-- 'bank'. Only adds: no existing row changes.
alter table home_player add column if not exists bank_gold bigint check (bank_gold >= 0);
alter table home_player add column if not exists bank_interest_day date;

insert into home_item (
  game_key, game_order, name, item_type, friendly_type_name, description,
  level_to_use, level_to_do, price_to_sell, price_to_buy,
  equipment_weapon_onehand, rarity, stackable, max_stack, updated_at, status
)
select v.*, now(), true from (values
  ('chave_de_bronze', 327, 'Chave de Bronze', 'key', 'Chave', 'Abre um baú de bronze com a Banqueira Odete.', 1, 1, 10, 0, true, 'common', true, 50),
  ('chave_de_prata', 328, 'Chave de Prata', 'key', 'Chave', 'Abre um baú de prata com a Banqueira Odete.', 1, 1, 30, 0, true, 'rare', true, 50),
  ('chave_de_ouro', 329, 'Chave de Ouro', 'key', 'Chave', 'Abre um baú de ouro com a Banqueira Odete.', 1, 1, 100, 0, true, 'epic', true, 50)
) as v(game_key, game_order, name, item_type, friendly_type_name, description,
       level_to_use, level_to_do, price_to_sell, price_to_buy,
       equipment_weapon_onehand, rarity, stackable, max_stack)
where not exists (select 1 from home_item i where i.game_key = v.game_key);

-- Switched on again after an undo, which only switches them off.
update home_item set status = true where game_key in ('chave_de_bronze', 'chave_de_prata', 'chave_de_ouro') and not status;

-- The game downloads the items again.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
