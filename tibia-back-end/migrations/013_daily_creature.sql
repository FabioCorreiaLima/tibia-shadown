-- Creature of the day: each day one kind of monster, the same for every
-- player, leaves experience in double. Only creates one new home_* table and
-- seeds the six monster families of the game; running this file twice is safe.
create table if not exists home_daily_creature (
  family varchar(32) primary key,
  game_order smallint not null default 0,
  name varchar(60) not null,
  description text not null,
  experience_multiplier numeric(4, 2) not null default 2 check (experience_multiplier >= 1),
  active boolean not null default true
);

insert into home_daily_creature (family, game_order, name, description, experience_multiplier) values
  ('poisonslime', 1, 'Gosmas', 'Todas as gosmas deixam experiência em dobro hoje.', 2),
  ('bushmage', 2, 'Arbustos magos', 'Os arbustos que lançam magias deixam experiência em dobro hoje.', 2),
  ('bushsniper', 3, 'Arbustos atiradores', 'Os arbustos que atiram espinhos deixam experiência em dobro hoje.', 2),
  ('firesprite', 4, 'Fogos-fátuos', 'Os pequenos espíritos de chama deixam experiência em dobro hoje.', 2),
  ('electricsprite', 5, 'Espíritos elementais', 'Os espíritos dos elementos deixam experiência em dobro hoje.', 2),
  ('skeleton', 6, 'Esqueletos', 'Os esqueletos deixam experiência em dobro hoje.', 2)
on conflict (family) do nothing;
