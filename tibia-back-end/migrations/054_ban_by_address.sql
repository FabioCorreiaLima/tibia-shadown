-- 054: a GM bans an account from the game, and with it the network it plays from.
-- Only nullable columns in home_customuser, next to ban_until and ban_reason,
-- which the site already had; nothing the site has changes.
-- * last_address: the network the account last played from (an IPv4 address or
--   the /64 of an IPv6 one). Only the last one is kept.
-- * ban_address, ban_address_until: the network closed with the ban, and until when.
set local lock_timeout = '10s';

alter table home_customuser add column if not exists last_address varchar(45);
alter table home_customuser add column if not exists ban_address varchar(45);
alter table home_customuser add column if not exists ban_address_until timestamptz;
