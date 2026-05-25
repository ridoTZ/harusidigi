-- Global SMS API credentials (one row for the whole app).
-- Templates remain per-event in harusi_sms_templates.
create table if not exists public.harusi_sms_settings (
  id text primary key default 'global',
  api_token text not null default '',
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint harusi_sms_settings_singleton check (id = 'global')
);

insert into public.harusi_sms_settings (id, api_token)
values ('global', '')
on conflict (id) do nothing;

-- Sender IDs: see harusi_sms_sender_ids.sql

create table if not exists public.harusi_sms_invite_logs (
  id uuid default gen_random_uuid() primary key,
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  guest_id uuid not null references public.harusi_guests (id) on delete cascade,
  phone text not null,
  message_body text not null,
  provider_message_id text,
  provider_status text,
  error_message text,
  created_at timestamptz default now()
);

create index if not exists harusi_sms_invite_logs_event_id_idx
  on public.harusi_sms_invite_logs (event_id);

alter table public.harusi_sms_settings enable row level security;
alter table public.harusi_sms_invite_logs enable row level security;

create policy "Authenticated users manage global SMS settings"
  on public.harusi_sms_settings
  for all
  to authenticated
  using (id = 'global')
  with check (id = 'global');

create policy "Users read SMS logs for own events"
  on public.harusi_sms_invite_logs
  for select
  using (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_invite_logs.event_id and e.creator_id = auth.uid()
    )
  );

create policy "Users insert SMS logs for own events"
  on public.harusi_sms_invite_logs
  for insert
  with check (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_invite_logs.event_id and e.creator_id = auth.uid()
    )
  );
