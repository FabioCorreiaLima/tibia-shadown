-- One-time codes for "Esqueci a senha". A new game table only: the site's own
-- tables are not changed, the new password is written to home_customuser in
-- the same Django format the site uses.
create table if not exists game_password_reset (
  id          uuid        primary key,
  user_id     bigint      not null references home_customuser(id) on delete cascade,
  -- sha256 of the code; the code itself is never stored.
  code_hash   char(64)    not null,
  expires_at  timestamptz not null,
  attempts    int         not null default 0,
  used_at     timestamptz,
  created_at  timestamptz not null default now()
);

create index if not exists game_password_reset_user_idx on game_password_reset (user_id);
