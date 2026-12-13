-- Rendezvous: two people share one couple code; missions and hearts sync between their phones.
-- Users are Supabase anonymous auth users (one per install), so there is no sign-up screen.

create table public.couples (
  code text primary key,
  created_at timestamptz not null default now()
);

create table public.members (
  user_id uuid primary key references auth.users (id) on delete cascade,
  couple_code text not null references public.couples (code) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  -- Starter balance so the Rewards tab is usable on day one.
  hearts integer not null default 120 check (hearts >= 0),
  created_at timestamptz not null default now()
);
create index members_couple_code_idx on public.members (couple_code);

create table public.missions (
  id uuid primary key default gen_random_uuid(),
  couple_code text not null references public.couples (code) on delete cascade,
  sender_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  details text not null default '',
  latitude double precision not null,
  longitude double precision not null,
  radius_meters double precision not null default 120,
  meet_latitude double precision,
  meet_longitude double precision,
  pickup_address text,
  meet_address text,
  duration_minutes integer,
  heart_reward integer not null default 50 check (heart_reward between 0 and 1000),
  direct_reward_text text,
  requires_photo_proof boolean not null default false,
  status text not null default 'waiting'
    check (status in ('waiting', 'active', 'pendingApproval', 'completed', 'expired')),
  picked_up boolean not null default false,
  started_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index missions_couple_code_idx on public.missions (couple_code);
create index missions_sender_id_idx on public.missions (sender_id);

-- The caller's couple. SECURITY DEFINER so RLS policies can use it without recursing into members' own policy.
create function public.my_couple()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select couple_code from public.members where user_id = (select auth.uid())
$$;

alter table public.couples enable row level security;
alter table public.members enable row level security;
alter table public.missions enable row level security;

create policy "read own couple" on public.couples
  for select to authenticated using (code = (select public.my_couple()));

-- Members are read-only from the client; joining and hearts go through the functions below.
create policy "read couple members" on public.members
  for select to authenticated using (couple_code = (select public.my_couple()));

create policy "read couple missions" on public.missions
  for select to authenticated using (couple_code = (select public.my_couple()));

create policy "send missions" on public.missions
  for insert to authenticated
  with check (couple_code = (select public.my_couple()) and sender_id = (select auth.uid()));

-- Either partner moves a mission along (start, picked up, proof). Completing it pays hearts, so that is RPC-only.
create policy "update couple missions" on public.missions
  for update to authenticated
  using (couple_code = (select public.my_couple()))
  with check (couple_code = (select public.my_couple()) and status <> 'completed');

create policy "sender deletes missions" on public.missions
  for delete to authenticated
  using (couple_code = (select public.my_couple()) and sender_id = (select auth.uid()));

create function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger missions_touch before update on public.missions
  for each row execute function public.touch_updated_at();

-- Start a new couple and become its first member. Returns the code to share.
create function public.create_couple(p_name text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
begin
  if (select auth.uid()) is null then
    raise exception 'not signed in';
  end if;
  loop
    v_code := 'RDV-' || lpad((floor(random() * 10000))::int::text, 4, '0');
    exit when not exists (select 1 from public.couples where code = v_code);
  end loop;
  insert into public.couples (code) values (v_code);
  insert into public.members (user_id, couple_code, name)
  values ((select auth.uid()), v_code, p_name)
  on conflict (user_id) do update set couple_code = excluded.couple_code, name = excluded.name;
  return v_code;
end;
$$;

-- Join a partner's couple by code. A couple holds two people.
create function public.join_couple(p_code text, p_name text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text := upper(trim(p_code));
begin
  if (select auth.uid()) is null then
    raise exception 'not signed in';
  end if;
  if not exists (select 1 from public.couples where code = v_code) then
    raise exception 'No couple with code %', v_code;
  end if;
  if (select count(*) from public.members
      where couple_code = v_code and user_id <> (select auth.uid())) >= 2 then
    raise exception 'That couple already has two people';
  end if;
  insert into public.members (user_id, couple_code, name)
  values ((select auth.uid()), v_code, p_name)
  on conflict (user_id) do update set couple_code = excluded.couple_code, name = excluded.name;
  return v_code;
end;
$$;

-- Sender approves the proof: mission completes and the partner who ran it gets the hearts.
create function public.approve_mission(p_mission_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reward integer;
  v_couple text;
begin
  update public.missions
     set status = 'completed'
   where id = p_mission_id
     and sender_id = (select auth.uid())
     and status = 'pendingApproval'
  returning heart_reward, couple_code into v_reward, v_couple;

  if v_reward is null then
    raise exception 'Mission is not waiting for your approval';
  end if;

  update public.members
     set hearts = hearts + v_reward
   where couple_code = v_couple and user_id <> (select auth.uid());
  return v_reward;
end;
$$;

-- Spend your own hearts on a reward. Returns the new balance, or raises if you can't afford it.
create function public.redeem_hearts(p_cost integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_balance integer;
begin
  update public.members
     set hearts = hearts - p_cost
   where user_id = (select auth.uid()) and p_cost > 0 and hearts >= p_cost
  returning hearts into v_balance;
  if v_balance is null then
    raise exception 'Not enough hearts';
  end if;
  return v_balance;
end;
$$;

revoke execute on function public.create_couple(text) from public, anon;
revoke execute on function public.join_couple(text, text) from public, anon;
revoke execute on function public.approve_mission(uuid) from public, anon;
revoke execute on function public.redeem_hearts(integer) from public, anon;
grant execute on function public.create_couple(text) to authenticated;
grant execute on function public.join_couple(text, text) to authenticated;
grant execute on function public.approve_mission(uuid) to authenticated;
grant execute on function public.redeem_hearts(integer) to authenticated;

alter publication supabase_realtime add table public.missions, public.members;
