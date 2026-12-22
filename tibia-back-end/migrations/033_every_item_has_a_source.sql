-- 033: every item of the sheet can be had. The shops got only 99 of the 327 and the
-- monsters drop up to a few levels above their stage, so 78 items had no source.
--   * the merchants also sell the common, uncommon and rare items they lacked;
--   * the bosses of the two highest stages may leave the other 78 as a rare prize.
-- Only adds: a nullable column, new rows and new keys at the end of 3 lists.

-- 1. What the merchants start to sell, after what they already sell.
create temp table new_stock (merchant text, item text, pos int generated always as identity) on commit drop;
insert into new_stock (merchant, item) values
  ('general', 'tocha_acesa'), ('general', 'espelho_lunar'), ('general', 'ocarina_escaravelho'), ('general', 'trompa_de_concha'),
  ('general', 'violino_osseo'), ('general', 'capturador_de_sol'), ('general', 'anel_da_natureza'),
  ('smith', 'espada_hyliana'), ('smith', 'armadura_de_dragao'), ('smith', 'calcas_verdes'), ('smith', 'calcas_vermelhas'),
  ('smith', 'calcas_de_dragao'), ('smith', 'botas_de_escamas_de_dragao'), ('smith', 'capacete_de_terra'), ('smith', 'chapeu_de_dragao'),
  ('smith', 'capacete_de_dragao'), ('smith', 'escudo_de_dragao'), ('smith', 'escudo_de_escamas_de_dragao'), ('smith', 'manto_da_terra'),
  ('smith', 'presa_dilacerante'), ('smith', 'machado_de_ferro'), ('smith', 'calcas_demoniacas'), ('smith', 'calcas_douradas'),
  ('magic', 'cajado_de_gelo'), ('magic', 'varinha_do_dragao'), ('magic', 'livro_da_alma'), ('magic', 'anel_da_natureza');
update home_npcitemssells x set itens = x.itens || (
    select coalesce(jsonb_agg(s.item order by s.pos), '[]'::jsonb) from new_stock s
     where s.merchant = npc.game_key and not x.itens ? s.item)
  from home_npc npc
 where npc.id = x.npc_id and npc.game_key in (select merchant from new_stock);

-- 2. A prize falls whatever the level of the stage. Empty means it follows the level.
alter table home_monsterloot add column if not exists any_level boolean;

create temp table prizes (boss text, item text, weight float8) on commit drop;
insert into prizes values
  ('vampire_lord', 'mochila_demoniaca', 0.2), ('vampire_lord', 'mochila_do_lobo', 0.2), ('vampire_lord', 'cajado_da_vibora', 0.2), ('vampire_lord', 'varinha_da_tempestade', 0.2),
  ('vampire_lord', 'colar_forte', 0.2), ('vampire_lord', 'espada_cristalina', 0.2), ('vampire_lord', 'espada_da_corrupcao', 0.2), ('vampire_lord', 'flecha_de_diamante', 0.2),
  ('vampire_lord', 'armadura_sagrada', 0.2), ('vampire_lord', 'tunica_negra', 0.2), ('vampire_lord', 'livro_glacial_mistico', 0.2), ('vampire_lord', 'colar_prismatico', 0.2),
  ('vampire_lord', 'anel_de_plasma_azul', 0.2), ('vampire_lord', 'anel_de_plasma_vermelho', 0.2), ('vampire_lord', 'anel_de_plasma_verde', 0.2), ('vampire_lord', 'virote_cristalino_prime', 0.2),
  ('vampire_lord', 'estrela_real', 0.2), ('vampire_lord', 'besta_real', 0.2), ('vampire_lord', 'cajado_glacial_mistico', 0.2), ('vampire_lord', 'varinha_glacial_mistica', 0.2),
  ('vampire_lord', 'arco_glacial_mistico', 0.2), ('vampire_lord', 'armadura_viva', 0.2), ('vampire_lord', 'calcas_da_corrupcao', 0.2), ('vampire_lord', 'amuleto_de_plasma_azul', 0.2),
  ('vampire_lord', 'amuleto_de_plasma_verde', 0.2), ('vampire_lord', 'amuleto_de_plasma_vermelho', 0.2), ('vampire_lord', 'espada_matadora_de_dragoes', 0.2), ('vampire_lord', 'machado_amaldicoado', 0.2),
  ('vampire_lord', 'espada_dourada', 0.2), ('vampire_lord', 'virote_infernal', 0.2), ('vampire_lord', 'varinha_do_fogo_infernal', 0.2), ('vampire_lord', 'besta_glacial_mistica', 0.2),
  ('vampire_lord', 'armadura_da_corrupcao', 0.2), ('vampire_lord', 'escudo_glacial_mistico', 0.2), ('vampire_lord', 'livro_da_corrupcao', 0.2), ('vampire_lord', 'cajado_energizado', 0.2),
  ('flesh_warlock', 'arco_da_corrupcao', 0.1), ('flesh_warlock', 'besta_da_corrupcao', 0.1), ('flesh_warlock', 'virote_espectral', 0.1), ('flesh_warlock', 'capacete_de_guerreiro_maldito', 0.1),
  ('flesh_warlock', 'capacete_de_arqueiro_maldito', 0.1), ('flesh_warlock', 'chapeu_de_curandeiro_maldito', 0.1), ('flesh_warlock', 'chapeu_de_mago_maldito', 0.1), ('flesh_warlock', 'livro_umbral', 0.1),
  ('flesh_warlock', 'machado_da_corrupcao', 0.1), ('flesh_warlock', 'espada_do_falcao', 0.1), ('flesh_warlock', 'cajado_amaldicoado', 0.1), ('flesh_warlock', 'varinha_amaldicoada', 0.1),
  ('flesh_warlock', 'arco_amaldicoado', 0.1), ('flesh_warlock', 'besta_amaldicoada', 0.1), ('flesh_warlock', 'tunica_amaldicoada', 0.1), ('flesh_warlock', 'capa_amaldicoada', 0.1),
  ('flesh_warlock', 'placa_amaldicoada', 0.1), ('flesh_warlock', 'armadura_amaldicoada', 0.1), ('flesh_warlock', 'calcas_malditas', 0.1), ('flesh_warlock', 'calcas_maldita', 0.1),
  ('flesh_warlock', 'caminhante_maldito', 0.1), ('flesh_warlock', 'canelas_malditas', 0.1), ('flesh_warlock', 'botas_de_arqueiro_malditas', 0.1), ('flesh_warlock', 'botas_de_guerreiro_malditas', 0.1),
  ('flesh_warlock', 'botas_de_mago_malditas', 0.1), ('flesh_warlock', 'botas_de_curandeiro_malditas', 0.1), ('flesh_warlock', 'coroa_do_falcao', 0.1), ('flesh_warlock', 'escudo_maldito', 0.1),
  ('flesh_warlock', 'escudo_da_corrupcao', 0.1), ('flesh_warlock', 'livro_maldito', 0.1), ('flesh_warlock', 'ombreira_maldita', 0.1), ('flesh_warlock', 'espada_longa_magica', 0.1),
  ('flesh_warlock', 'machado_de_batalha_do_falcao', 0.1), ('flesh_warlock', 'cajado_do_falcao', 0.1), ('flesh_warlock', 'varinha_do_falcao', 0.1), ('flesh_warlock', 'arco_do_falcao', 0.1),
  ('flesh_warlock', 'besta_forjada', 0.1), ('flesh_warlock', 'armadura_do_falcao', 0.1), ('flesh_warlock', 'calcas_do_falcao', 0.1), ('flesh_warlock', 'capacete_do_falcao', 0.1),
  ('flesh_warlock', 'escudo_do_falcao', 0.1), ('flesh_warlock', 'escudo_emblematico_de_falcao', 0.1);
insert into home_monsterloot (
  monster_id, item_id, drop_chance, drop_min, drop_max,
  max_bonus_attack, max_bonus_defense, max_bonus_food_heal_amount, max_bonus_food_mana_amount, max_bonus_magic,
  max_bonus_potion_attack_amount, max_bonus_potion_defense_amount, max_bonus_potion_effect_duration,
  max_bonus_potion_heal_amount, max_bonus_potion_mana_amount, max_bonus_movement_speed_to_travel, max_bonus_slot,
  bonus_attack_chance, bonus_defense_chance, bonus_food_heal_amount_chance, bonus_food_mana_amount_chance,
  bonus_magic_chance, bonus_potion_attack_amount_chance, bonus_potion_defense_amount_chance,
  bonus_potion_effect_duration_chance, bonus_potion_heal_amount_chance, bonus_potion_mana_amount_chance,
  bonus_movement_speed_to_travel_chance, bonus_slot_chance, bonus_potion_magic_amount_chance,
  bonus_potion_movement_speed_to_travel_amount_chance, max_bonus_potion_magic_amount,
  max_bonus_potion_movement_speed_to_travel_amount, any_level)
select m.id, i.id, p.weight, 1, 1,
       0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, true
  from prizes p
  join home_monster m on m.game_key = p.boss
  join home_item i on i.game_key = p.item
on conflict (item_id, monster_id) do nothing;

-- 3. Nothing may be left out.
do $$
declare
  missing text;
begin
  select string_agg(p.item, ', ') into missing from prizes p where not exists (
    select 1 from home_monsterloot x join home_monster m on m.id = x.monster_id join home_item i on i.id = x.item_id
     where m.game_key = p.boss and i.game_key = p.item and x.any_level);
  if missing is not null then
    raise exception '033: no prize for %', missing;
  end if;
  select string_agg(s.item, ', ') into missing from new_stock s where not exists (
    select 1 from home_npcitemssells x join home_npc n on n.id = x.npc_id
     where n.game_key = s.merchant and x.itens ? s.item);
  if missing is not null then
    raise exception '033: nobody sells %', missing;
  end if;
end $$;

-- 4. The game downloads the new lists.
insert into home_content_version (id, version) values (1, 1)
on conflict (id) do update set version = home_content_version.version + 1, updated_at = now();
