-- 061: which messages between friends were not read yet. The friendships and the
-- messages use the site's tables (home_friendrelation, home_chatlog); its old
-- messages have nothing here and count as read.
set local lock_timeout = '10s';
alter table home_chatlog add column if not exists unread bool;
create index if not exists home_chatlog_unread_idx on home_chatlog (receiver_id, sender_id) where unread;
