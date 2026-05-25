-- =============================================================================
-- HARUSI DIGITAL — RUN THIS ENTIRE FILE IN SUPABASE SQL EDITOR
-- Creates all tables needed for guests, SMS templates, and Send Invite.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1) EVENTS (if you already have this table, skip or comment out this section)
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_events (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  event_type text,
  emoji text,
  event_date date,
  timezone text default 'UTC',
  qr_token text,
  qr_payload jsonb default '{}'::jsonb,
  metadata jsonb default '{}'::jsonb,
  assistants_count int default 0,
  created_at timestamptz default now()
);

create index if not exists harusi_events_creator_id_idx on public.harusi_events (creator_id);

alter table public.harusi_events enable row level security;

drop policy if exists "Users manage own events" on public.harusi_events;
create policy "Users manage own events"
  on public.harusi_events for all
  using (creator_id = auth.uid())
  with check (creator_id = auth.uid());

-- -----------------------------------------------------------------------------
-- 2) GUESTS
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_guests (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  name text not null,
  phone text not null,
  email text,
  card_type text not null default 'single',
  guest_token text not null unique,
  qr_code text not null unique,
  checked_in boolean not null default false,
  checked_in_at timestamptz,
  created_at timestamptz default now()
);

create index if not exists harusi_guests_event_id_idx on public.harusi_guests (event_id);

alter table public.harusi_guests enable row level security;

drop policy if exists "Users manage guests for own events" on public.harusi_guests;
create policy "Users manage guests for own events"
  on public.harusi_guests for all
  using (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_guests.event_id and e.creator_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_guests.event_id and e.creator_id = auth.uid()
    )
  );

-- -----------------------------------------------------------------------------
-- NEW: GUEST DIGITAL E-CARDS
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_guest_ecards (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  guest_id uuid not null references public.harusi_guests (id) on delete cascade,
  storage_path text not null,
  public_url text not null,
  qr_value text not null,
  generated_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint harusi_guest_ecards_guest_event_key unique (guest_id, event_id)
);

create index if not exists harusi_guest_ecards_event_id_idx on public.harusi_guest_ecards (event_id);
create index if not exists harusi_guest_ecards_guest_id_idx on public.harusi_guest_ecards (guest_id);

alter table public.harusi_guest_ecards enable row level security;

drop policy if exists "Users manage guest ecards for own events" on public.harusi_guest_ecards;
create policy "Users manage guest ecards for own events"
  on public.harusi_guest_ecards for all
  using (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_guest_ecards.event_id and e.creator_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_guest_ecards.event_id and e.creator_id = auth.uid()
    )
  );

-- -----------------------------------------------------------------------------
-- 3) GLOBAL API TOKEN (one row: id = 'global')
-- -----------------------------------------------------------------------------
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

alter table public.harusi_sms_settings enable row level security;

drop policy if exists "Authenticated read global SMS settings" on public.harusi_sms_settings;
drop policy if exists "Authenticated users manage global SMS settings" on public.harusi_sms_settings;

create policy "Authenticated read global SMS settings"
  on public.harusi_sms_settings for select
  to authenticated using (id = 'global');

-- -----------------------------------------------------------------------------
-- 4) SENDER IDs (add rows manually — SMS or WhatsApp)
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_sms_sender_ids (
  id uuid primary key default gen_random_uuid(),
  sender_id text not null,
  channel text not null default 'sms',
  label text,
  is_active boolean not null default true,
  created_at timestamptz default now(),
  constraint harusi_sms_sender_ids_channel_check check (channel in ('sms', 'whatsapp')),
  constraint harusi_sms_sender_ids_sender_channel_key unique (sender_id, channel)
);

create index if not exists harusi_sms_sender_ids_channel_idx
  on public.harusi_sms_sender_ids (channel, is_active);

alter table public.harusi_sms_sender_ids enable row level security;

drop policy if exists "Authenticated users read sender IDs" on public.harusi_sms_sender_ids;
create policy "Authenticated users read sender IDs"
  on public.harusi_sms_sender_ids for select
  to authenticated using (is_active = true);

-- -----------------------------------------------------------------------------
-- 5) SMS TEMPLATE (one per event)
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_sms_templates (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  template_body text not null default '',
  whatsapp_template_body text not null default '',
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint harusi_sms_templates_event_id_key unique (event_id)
);

create index if not exists harusi_sms_templates_event_id_idx on public.harusi_sms_templates (event_id);

alter table public.harusi_sms_templates enable row level security;

drop policy if exists "Users manage SMS templates for own events" on public.harusi_sms_templates;
create policy "Users manage SMS templates for own events"
  on public.harusi_sms_templates for all
  using (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_templates.event_id and e.creator_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_templates.event_id and e.creator_id = auth.uid()
    )
  );

-- -----------------------------------------------------------------------------
-- 6) SMS SEND LOGS (optional history)
-- -----------------------------------------------------------------------------
create table if not exists public.harusi_sms_invite_logs (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  guest_id uuid not null references public.harusi_guests (id) on delete cascade,
  phone text not null,
  message_body text not null,
  provider_message_id text,
  provider_status text,
  error_message text,
  created_at timestamptz default now()
);

create index if not exists harusi_sms_invite_logs_event_id_idx on public.harusi_sms_invite_logs (event_id);

alter table public.harusi_sms_invite_logs enable row level security;

drop policy if exists "Users read SMS logs for own events" on public.harusi_sms_invite_logs;
drop policy if exists "Users insert SMS logs for own events" on public.harusi_sms_invite_logs;

create policy "Users read SMS logs for own events"
  on public.harusi_sms_invite_logs for select
  using (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_invite_logs.event_id and e.creator_id = auth.uid()
    )
  );

create policy "Users insert SMS logs for own events"
  on public.harusi_sms_invite_logs for insert
  with check (
    exists (
      select 1 from public.harusi_events e
      where e.id = harusi_sms_invite_logs.event_id and e.creator_id = auth.uid()
    )
  );

-- =============================================================================
-- AFTER RUNNING: ADD YOUR DATA (edit values below)
-- =============================================================================

-- NexSMS Bearer token (Postman docs → Authorization → Bearer Authentication)
update public.harusi_sms_settings
set
  api_token = 'PASTE_YOUR_NEXSMS_BEARER_TOKEN',
  updated_at = now()
where id = 'global';

-- Sender IDs (app loads these — you select in Send Invite UI)
insert into public.harusi_sms_sender_ids (sender_id, label, channel, is_active)
values
  ('137', 'SMS Line 1', 'sms', true),
  ('HARUSI_WA', 'WhatsApp Line', 'whatsapp', true)
on conflict (sender_id, channel) do update
  set label = excluded.label, is_active = excluded.is_active;
