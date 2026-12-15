-- The Forgotten Crypt and the Poison Swamp now have scenes and bosses
-- (Rei Ossário and Hidra do Lodo), so the portal can open them.
-- Only touches game_stage rows; site tables stay as they are.
update game_stage
   set available = true,
       description = case id
         when 'forgotten_crypt' then 'Mortos-vivos guardam os túmulos dos antigos reis. Chefe: Rei Ossário.'
         when 'poison_swamp'    then 'Slimes venenosos e criaturas do lodo. Chefe: Hidra do Lodo.'
       end
 where id in ('forgotten_crypt', 'poison_swamp');

update game_stage set description = 'Esqueletos, slimes, arqueiros e magos do mato. Chefe: Matriarca dos Espinhos.' where id = 'dark_forest';
update game_stage set description = 'Soldados esqueleto, slimes sombrios e espíritos da terra. Chefe: Olho Coroado.' where id = 'ancient_ruins';
update game_stage set description = 'Criaturas do gelo. Chefe: Colosso Glacial.' where id = 'ice_caverns';
