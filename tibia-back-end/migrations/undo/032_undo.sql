-- Undo 032: the GM account goes back to a common one. Run by hand only. Then:
--   delete from api_schema_migrations where name = '032_gm_account.sql';
update home_account set account_type = 1
 where id = (select account_id from home_player where name = 'Mestre Shadown')
   and account_type = 4;
