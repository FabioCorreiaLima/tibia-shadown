-- Undo 061: every message counts as read; the friends and what they wrote stay.
-- Run by hand only, in one transaction (psql -1). Then:
--   delete from api_schema_migrations where name = '061_friend_messages.sql';
drop index if exists home_chatlog_unread_idx;
alter table home_chatlog drop column if exists unread;
