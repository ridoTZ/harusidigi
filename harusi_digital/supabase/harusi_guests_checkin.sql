-- Guest check-in columns (run in Supabase SQL editor)

alter table public.harusi_guests
  add column if not exists checked_in boolean not null default false;

alter table public.harusi_guests
  add column if not exists checked_in_at timestamptz;

create index if not exists harusi_guests_event_checked_in_idx
  on public.harusi_guests (event_id, checked_in);
