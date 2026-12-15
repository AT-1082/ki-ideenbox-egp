-- =====================================================
-- KI-Ideenbox EG-P  |  Supabase Setup (einmal ausführen)
-- Supabase -> SQL Editor -> New snippet -> alles einfügen -> Run
-- Ändert NICHTS an bestehenden Tabellen (z.B. Travel Together)
-- =====================================================

-- 1) Tabellen ------------------------------------------------
create table if not exists public.ki_ideas (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  title       text not null check (char_length(title) between 3 and 120),
  problem     text not null check (char_length(problem) between 3 and 2000),
  ki_idea     text check (char_length(ki_idea) <= 2000),
  department  text check (department in ('EG-P2','EG-P3','Andere')),
  category    text check (char_length(category) <= 40),
  frequency   text check (char_length(frequency) <= 40),
  time_lost   text check (char_length(time_lost) <= 40),
  author      text check (char_length(author) <= 60),
  status      text not null default 'Neu'
              check (status in ('Neu','In Prüfung','Umgesetzt','Nicht machbar'))
);

create table if not exists public.ki_votes (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  idea_id     bigint not null references public.ki_ideas(id) on delete cascade,
  voter_id    text not null check (char_length(voter_id) between 8 and 64),
  unique (idea_id, voter_id)
);

create table if not exists public.ki_comments (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  idea_id     bigint not null references public.ki_ideas(id) on delete cascade,
  author      text check (char_length(author) <= 60),
  body        text not null check (char_length(body) between 1 and 1000)
);

-- Admin-PIN (für Status ändern / löschen). Tabelle ist für Website NICHT lesbar.
create table if not exists public.ki_admin (
  id   int primary key default 1 check (id = 1),
  pin  text not null
);
-- Die Admin-PIN steht absichtlich NICHT hier (Repo ist öffentlich).
-- Nach diesem Skript separat ausführen:
--   insert into public.ki_admin (id, pin) values (1, 'DEINE-PIN')
--   on conflict (id) do update set pin = excluded.pin;

-- 2) Sicherheit (RLS) -----------------------------------------
alter table public.ki_ideas    enable row level security;
alter table public.ki_votes    enable row level security;
alter table public.ki_comments enable row level security;
alter table public.ki_admin    enable row level security;  -- keine Policy = niemand liest die PIN

drop policy if exists "ideas lesen"     on public.ki_ideas;
drop policy if exists "ideas anlegen"   on public.ki_ideas;
drop policy if exists "votes lesen"     on public.ki_votes;
drop policy if exists "votes anlegen"   on public.ki_votes;
drop policy if exists "comments lesen"  on public.ki_comments;
drop policy if exists "comments anlegen" on public.ki_comments;

create policy "ideas lesen"      on public.ki_ideas    for select to anon, authenticated using (true);
create policy "ideas anlegen"    on public.ki_ideas    for insert to anon, authenticated with check (status = 'Neu');
create policy "votes lesen"      on public.ki_votes    for select to anon, authenticated using (true);
create policy "votes anlegen"    on public.ki_votes    for insert to anon, authenticated with check (true);
create policy "comments lesen"   on public.ki_comments for select to anon, authenticated using (true);
create policy "comments anlegen" on public.ki_comments for insert to anon, authenticated with check (true);
-- Kein UPDATE/DELETE für normale Nutzer -> niemand kann fremde Ideen ändern oder löschen.

grant select, insert on public.ki_ideas, public.ki_votes, public.ki_comments to anon, authenticated;
revoke all on public.ki_admin from anon, authenticated;

-- 3) Admin-Funktionen (nur mit richtiger PIN) -----------------
create or replace function public.ki_set_status(p_id bigint, p_status text, p_pin text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from ki_admin where id = 1 and pin = p_pin) then
    return false;
  end if;
  update ki_ideas set status = p_status where id = p_id;
  return true;
end $$;

create or replace function public.ki_delete_idea(p_id bigint, p_pin text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from ki_admin where id = 1 and pin = p_pin) then
    return false;
  end if;
  delete from ki_ideas where id = p_id;
  return true;
end $$;

create or replace function public.ki_check_pin(p_pin text)
returns boolean language sql security definer set search_path = public as $$
  select exists (select 1 from ki_admin where id = 1 and pin = p_pin);
$$;

grant execute on function public.ki_set_status(bigint, text, text) to anon, authenticated;
grant execute on function public.ki_delete_idea(bigint, text)      to anon, authenticated;
grant execute on function public.ki_check_pin(text)                to anon, authenticated;
