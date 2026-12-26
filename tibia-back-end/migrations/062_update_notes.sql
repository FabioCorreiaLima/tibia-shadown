-- 062: what is new in the game, for its own window. Only one new row in
-- home_updatelog; update_type = 'game' keeps the notes of the old site apart.
-- The first line is the title and each other line is one thing that changed.
insert into home_updatelog (date, update_type, description, status)
select now(), 'game', E'Treino, missões e amigos\nPontos de treino: caçadas e o campo de treino dão pontos para subir ataque e defesa.\nMissões da Mestra Iara: a história de Sombraval em 26 capítulos, com ouro, experiência e chaves.\nAmigos: peça amizade pelo nome, veja quem está online e mande recados.\nFiltro de itens: o que você não quer carregar vira ouro no fim da caçada.\nBestiário: cada monstro abatido conta, paga ouro e aumenta seu dano nele.\nVIP com gemas, e troca de gemas por ouro entre jogadores.\nPoção de stamina com a Alquimista Nádia.', 'published'
 where not exists (select 1 from home_updatelog where update_type = 'game' and description like 'Treino, missões e amigos%');
