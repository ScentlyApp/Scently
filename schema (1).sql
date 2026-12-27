-- Scently beta schema. Paste into Supabase > SQL Editor > New query > Run.

-- 1. Each person's wardrobe
create table if not exists public.wardrobes (
  user_id uuid not null references auth.users(id) on delete cascade,
  bottle_id text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, bottle_id)
);
alter table public.wardrobes enable row level security;
drop policy if exists "own wardrobe select" on public.wardrobes;
drop policy if exists "own wardrobe insert" on public.wardrobes;
drop policy if exists "own wardrobe delete" on public.wardrobes;
create policy "own wardrobe select" on public.wardrobes for select using (auth.uid() = user_id);
create policy "own wardrobe insert" on public.wardrobes for insert with check (auth.uid() = user_id);
create policy "own wardrobe delete" on public.wardrobes for delete using (auth.uid() = user_id);

-- 2. Wear reports (visible to everyone, written only by their author)
create table if not exists public.wear_reports (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  bottle_id text not null,
  temp_range text,
  note text check (char_length(note) <= 500),
  proj int check (proj between 0 and 5),
  lon int check (lon between 0 and 5),
  created_at timestamptz not null default now()
);
create index if not exists wear_reports_bottle_idx on public.wear_reports (bottle_id, created_at desc);
alter table public.wear_reports enable row level security;
drop policy if exists "wear reports public read" on public.wear_reports;
drop policy if exists "wear reports own insert" on public.wear_reports;
drop policy if exists "wear reports own delete" on public.wear_reports;
create policy "wear reports public read" on public.wear_reports for select using (true);
create policy "wear reports own insert" on public.wear_reports for insert with check (auth.uid() = user_id);
create policy "wear reports own delete" on public.wear_reports for delete using (auth.uid() = user_id);

-- 3. Layering combo votes (one vote per person per combo)
create table if not exists public.combo_votes (
  user_id uuid not null references auth.users(id) on delete cascade,
  combo_key text not null,
  vote text not null check (vote in ('up','down')),
  updated_at timestamptz not null default now(),
  primary key (user_id, combo_key)
);
alter table public.combo_votes enable row level security;
drop policy if exists "own votes select" on public.combo_votes;
drop policy if exists "own votes insert" on public.combo_votes;
drop policy if exists "own votes update" on public.combo_votes;
drop policy if exists "own votes delete" on public.combo_votes;
create policy "own votes select" on public.combo_votes for select using (auth.uid() = user_id);
create policy "own votes insert" on public.combo_votes for insert with check (auth.uid() = user_id);
create policy "own votes update" on public.combo_votes for update using (auth.uid() = user_id);
create policy "own votes delete" on public.combo_votes for delete using (auth.uid() = user_id);

-- Totals anyone can read, without exposing who voted
create or replace function public.combo_tally()
returns table (combo_key text, up bigint, down bigint)
language sql security definer set search_path = public as $$
  select combo_key,
         count(*) filter (where vote = 'up'),
         count(*) filter (where vote = 'down')
  from public.combo_votes group by combo_key;
$$;
grant execute on function public.combo_tally() to anon, authenticated;

-- 4. Scent suggestions (anyone can submit; only you can read them in the dashboard)
create table if not exists public.suggestions (
  id bigint generated always as identity primary key,
  user_id uuid default auth.uid(),
  house text not null check (char_length(house) <= 80),
  name text not null check (char_length(name) <= 80),
  reason text check (char_length(reason) <= 500),
  created_at timestamptz not null default now()
);
alter table public.suggestions enable row level security;
drop policy if exists "anyone can suggest" on public.suggestions;
create policy "anyone can suggest" on public.suggestions for insert with check (true);
