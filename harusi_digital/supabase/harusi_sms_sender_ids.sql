-- Sender IDs managed in Supabase only (not in the app UI).
-- channel: 'sms' or 'whatsapp'
-- API token: harusi_sms_settings (id = 'global')
create table if not exists public.harusi_sms_sender_ids (
  id uuid default gen_random_uuid() primary key,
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

drop policy if exists "Authenticated users manage sender IDs" on public.harusi_sms_sender_ids;

create policy "Authenticated users read sender IDs"
  on public.harusi_sms_sender_ids
  for select
  to authenticated
  using (true);

-- Example rows (edit in Supabase):
-- insert into public.harusi_sms_sender_ids (sender_id, label, channel) values
--   ('137', 'SMS Main', 'sms'),
--   ('HARUSI_WA', 'WhatsApp', 'whatsapp');
