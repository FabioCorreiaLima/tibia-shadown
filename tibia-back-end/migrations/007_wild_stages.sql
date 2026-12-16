-- Five more stages with their own themes and bosses: Oásis das Dunas,
-- Porto Naufragado, Forja Vulcânica, Bosque dos Cogumelos and Cidadela
-- Celeste. Only adds game_stage rows; site tables stay as they are, and
-- running this file twice is safe.
insert into game_stage (id, title, description, level_required, sort_order, available) values
  ('oasis_das_dunas', 'Oásis das Dunas', 'Areia quente, palmeiras em volta de um lago e tendas de viajantes. Chefe: Escaravelho das Dunas.', 5, 12, true),
  ('porto_naufragado', 'Porto Naufragado', 'Píeres de madeira sobre o mar, caixotes e um mastro partido na praia. Chefe: Caranguejo Couraçado.', 30, 13, true),
  ('forja_vulcanica', 'Forja Vulcânica', 'Rios de lava, bigornas e braseiros no chão de basalto. Chefe: Ferreiro de Magma.', 45, 14, true),
  ('bosque_dos_cogumelos', 'Bosque dos Cogumelos', 'Um bosque escuro de cogumelos gigantes que brilham. Chefe: Rainha dos Esporos.', 55, 15, true),
  ('cidadela_celeste', 'Cidadela Celeste', 'Plataformas de pedra sobre as nuvens, ligadas por pontes. Chefe: Grifo da Tempestade.', 65, 16, true)
on conflict (id) do nothing;
