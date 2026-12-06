-- Itinera: banco de dados no Supabase
-- Tabelas com prefixo itinera_ para morar no mesmo projeto do amigo oculto.
-- Cole tudo no SQL Editor do Supabase e clique em Run.

create table if not exists itinera_trips (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references auth.users on delete cascade default auth.uid(),
  name text not null,
  destination text,
  start_date date,
  end_date date,
  invite_code text unique not null,
  hotel jsonb,
  airport jsonb,
  center jsonb,
  days int,
  companions text,
  interests text[],
  pace int,
  created_at timestamptz default now()
);

create table if not exists itinera_trip_members (
  trip_id uuid references itinera_trips on delete cascade,
  user_id uuid references auth.users on delete cascade,
  display_name text,
  budget int default 2 check (budget between 1 and 3),
  joined_at timestamptz default now(),
  primary key (trip_id, user_id)
);

create table if not exists itinera_places (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references itinera_trips on delete cascade,
  name text not null,
  category text,
  price int default 2 check (price between 1 and 3),
  lat double precision,
  lng double precision,
  reel_url text,
  note text,
  day int,
  added_by uuid default auth.uid(),
  added_name text,
  created_at timestamptz default now()
);

create table if not exists itinera_votes (
  place_id uuid references itinera_places on delete cascade,
  trip_id uuid references itinera_trips on delete cascade,
  user_id uuid default auth.uid(),
  primary key (place_id, user_id)
);

create or replace function itinera_is_member(t uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from itinera_trip_members where trip_id = t and user_id = auth.uid())
$$;

create or replace function itinera_join_trip(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  select id into t from itinera_trips where invite_code = upper(trim(p_code));
  if t is null then raise exception 'Código não encontrado.'; end if;
  insert into itinera_trip_members (trip_id, user_id, display_name)
  values (t, auth.uid(), p_name) on conflict do nothing;
  return t;
end $$;

alter table itinera_trips enable row level security;
alter table itinera_trip_members enable row level security;
alter table itinera_places enable row level security;
alter table itinera_votes enable row level security;

create policy "ver viagem" on itinera_trips for select using (owner = auth.uid() or itinera_is_member(id));
create policy "criar viagem" on itinera_trips for insert with check (owner = auth.uid());
create policy "editar viagem" on itinera_trips for update using (itinera_is_member(id));
create policy "apagar viagem" on itinera_trips for delete using (owner = auth.uid());

create policy "ver membros" on itinera_trip_members for select using (itinera_is_member(trip_id));
create policy "dono entra" on itinera_trip_members for insert with check (
  user_id = auth.uid() and exists (select 1 from itinera_trips where id = trip_id and owner = auth.uid()));
create policy "mudar meu orcamento" on itinera_trip_members for update using (user_id = auth.uid());
create policy "sair da viagem" on itinera_trip_members for delete using (user_id = auth.uid());

create policy "lugares do grupo" on itinera_places for all using (itinera_is_member(trip_id)) with check (itinera_is_member(trip_id));

create policy "ver votos" on itinera_votes for select using (itinera_is_member(trip_id));
create policy "votar" on itinera_votes for insert with check (itinera_is_member(trip_id) and user_id = auth.uid());
create policy "tirar voto" on itinera_votes for delete using (user_id = auth.uid());

-- Itinera v3: horário de cada item do dia (café, manhã, almoço, tarde, jantar, noite)
alter table itinera_places add column if not exists slot text;
-- Itinera v4: como o grupo vai (avião ou carro) e o custo da ida e volta
alter table itinera_trips add column if not exists transport jsonb;
-- Permissões para quem está logado
grant select, insert, update, delete on itinera_trips, itinera_trip_members, itinera_places, itinera_votes to authenticated;
grant execute on function itinera_is_member(uuid), itinera_join_trip(text, text) to authenticated;
