-- انسخ هذا الكود وشغّله في SQL Editor داخل لوحة تحكم Supabase

create table if not exists page_views (
  id uuid default gen_random_uuid() primary key,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  page_path text not null,
  referrer text,
  country text,
  city text,
  device_type text,
  browser text,
  session_id text
);

create index if not exists idx_page_views_created_at on page_views (created_at desc);

alter table page_views enable row level security;

drop policy if exists "Allow public insert" on page_views;
create policy "Allow public insert" on page_views
  for insert with check (true);

drop policy if exists "Allow authenticated select" on page_views;
create policy "Allow authenticated select" on page_views
  for select using (auth.role() = 'authenticated');

drop policy if exists "Allow authenticated delete" on page_views;
create policy "Allow authenticated delete" on page_views
  for delete using (auth.role() = 'authenticated');
