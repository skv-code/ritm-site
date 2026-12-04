-- Выполните этот файл целиком в Supabase: SQL Editor -> New query -> Run.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  currency text not null default '₽'
);

create table if not exists public.tasks (
  id text primary key default gen_random_uuid()::text,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 120),
  date date not null,
  due_at timestamptz,
  reminder_sent boolean not null default false,
  priority text not null default 'medium' check (priority in ('high', 'medium', 'low')),
  done boolean not null default false,
  created_at timestamptz not null default now()
);

-- Для уже созданной базы эти ALTER-команды добавят поля напоминаний без удаления данных.
alter table public.tasks add column if not exists due_at timestamptz;
alter table public.tasks add column if not exists reminder_sent boolean not null default false;

create table if not exists public.expenses (
  id text primary key default gen_random_uuid()::text,
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null check (category in ('food', 'transport', 'fun', 'other')),
  amount numeric(16, 2) not null check (amount > 0),
  date date not null,
  comment text not null default '' check (char_length(comment) <= 120),
  created_at timestamptz not null default now()
);

create table if not exists public.telegram_links (
  telegram_id bigint primary key,
  user_id uuid not null unique references auth.users(id) on delete cascade,
  linked_at timestamptz not null default now()
);

create table if not exists public.telegram_link_codes (
  code text primary key check (code ~ '^[A-F0-9]{32}$'),
  user_id uuid not null references auth.users(id) on delete cascade,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.tasks enable row level security;
alter table public.expenses enable row level security;
alter table public.telegram_links enable row level security;
alter table public.telegram_link_codes enable row level security;

drop policy if exists "Users manage their profile" on public.profiles;
drop policy if exists "Users manage their tasks" on public.tasks;
drop policy if exists "Users manage their expenses" on public.expenses;
drop policy if exists "Users create link codes" on public.telegram_link_codes;
drop policy if exists "Users read their link codes" on public.telegram_link_codes;
drop policy if exists "Users replace their link codes" on public.telegram_link_codes;

create policy "Users manage their profile" on public.profiles for all to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy "Users manage their tasks" on public.tasks for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Users manage their expenses" on public.expenses for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Users create link codes" on public.telegram_link_codes for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "Users read their link codes" on public.telegram_link_codes for select to authenticated
  using (user_id = (select auth.uid()));
create policy "Users replace their link codes" on public.telegram_link_codes for delete to authenticated
  using (user_id = (select auth.uid()));

-- Клиенту сайта нельзя читать связи или link codes. Бот использует service role key
-- только на сервере и поэтому может выполнять привязку через Supabase REST API.
