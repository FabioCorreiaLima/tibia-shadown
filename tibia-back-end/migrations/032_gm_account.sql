-- 032: the account of the character "Mestre Shadown" becomes a GM (tests the
-- game with every stage open). Only that row of home_account changes. The
-- character is used to find it because e-mails don't belong in the repository.
update home_account set account_type = 4
 where id = (select account_id from home_player where name = 'Mestre Shadown')
   and account_type = 1;
