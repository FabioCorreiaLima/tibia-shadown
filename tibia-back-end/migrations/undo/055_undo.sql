-- Undoes 055_fields_and_supreme_spells.sql. Run by hand only, never by migrate.
begin;
delete from home_spellsplayer where spell_id in (select id from home_spells where game_key in (
  'laminas_em_volta', 'furacao_de_aco', 'terra_partida', 'circulo_de_flechas', 'juizo_de_luz', 'chuva_de_flechas', 'punhos_de_forca', 'tempestade_sombria', 'colheita_de_almas', 'espinhos_do_chao', 'era_do_gelo', 'furia_da_mata'));
delete from home_spells where game_key in (
  'laminas_em_volta', 'furacao_de_aco', 'terra_partida', 'circulo_de_flechas', 'juizo_de_luz', 'chuva_de_flechas', 'punhos_de_forca', 'tempestade_sombria', 'colheita_de_almas', 'espinhos_do_chao', 'era_do_gelo', 'furia_da_mata');
update home_content_version set version = version + 1, updated_at = now() where id = 1;
delete from api_schema_migrations where name = '055_fields_and_supreme_spells.sql';
commit;
