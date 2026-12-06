-- Itinera: banco de dados no Supabase
-- Cole tudo no SQL Editor do Supabase e clique em Run.

create table if not exists trips (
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

create table if not exists trip_members (
  trip_id uuid references trips on delete cascade,
  user_id uuid references auth.users on delete cascade,
  display_name text,
  budget int default 2 check (budget between 1 and 3),
  joined_at timestamptz default now(),
  primary key (trip_id, user_id)
);

create table if not exists places (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references trips on delete cascade,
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

create table if not exists votes (
  place_id uuid references places on delete cascade,
  trip_id uuid references trips on delete cascade,
  user_id uuid default auth.uid(),
  primary key (place_id, user_id)
);

create or replace function is_member(t uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from trip_members where trip_id = t and user_id = auth.uid())
$$;

create or replace function join_trip(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  select id into t from trips where invite_code = upper(trim(p_code));
  if t is null then raise exception 'Código não encontrado.'; end if;
  insert into trip_members (trip_id, user_id, display_name)
  values (t, auth.uid(), p_name) on conflict do nothing;
  return t;
end $$;

alter table trips enable row level security;
alter table trip_members enable row level security;
alter table places enable row level security;
alter table votes enable row level security;

create policy "ver viagem" on trips for select using (owner = auth.uid() or is_member(id));
create policy "criar viagem" on trips for insert with check (owner = auth.uid());
create policy "editar viagem" on trips for update using (is_member(id));
create policy "apagar viagem" on trips for delete using (owner = auth.uid());

create policy "ver membros" on trip_members for select using (is_member(trip_id));
create policy "dono entra" on trip_members for insert with check (
  user_id = auth.uid() and exists (select 1 from trips where id = trip_id and owner = auth.uid()));
create policy "mudar meu orcamento" on trip_members for update using (user_id = auth.uid());
create policy "sair da viagem" on trip_members for delete using (user_id = auth.uid());

create policy "lugares do grupo" on places for all using (is_member(trip_id)) with check (is_member(trip_id));

create policy "ver votos" on votes for select using (is_member(trip_id));
create policy "votar" on votes for insert with check (is_member(trip_id) and user_id = auth.uid());
create policy "tirar voto" on votes for delete using (user_id = auth.uid());

-- Itinera v3: horário de cada item do dia (café, manhã, almoço, tarde, jantar, noite)
alter table places add column if not exists slot text;
-- Itinera v4: como o grupo vai (avião ou carro) e o custo da ida e volta
alter table trips add column if not exists transport jsonb;
