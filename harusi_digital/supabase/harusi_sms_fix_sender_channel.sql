-- RUN THIS in Supabase SQL Editor to fix sender table + sample data.

-- 1) Add channel column if missing
alter table public.harusi_sms_sender_ids
  add column if not exists channel text not null default 'sms';

-- 2) Fix constraint: same sender_id allowed for sms vs whatsapp
alter table public.harusi_sms_sender_ids
  drop constraint if exists harusi_sms_sender_ids_sender_id_key;

alter table public.harusi_sms_sender_ids
  drop constraint if exists harusi_sms_sender_ids_sender_channel_key;

alter table public.harusi_sms_sender_ids
  drop constraint if exists harusi_sms_sender_ids_channel_check;

alter table public.harusi_sms_sender_ids
  add constraint harusi_sms_sender_ids_channel_check
  check (channel in ('sms', 'whatsapp'));

alter table public.harusi_sms_sender_ids
  add constraint harusi_sms_sender_ids_sender_channel_key
  unique (sender_id, channel);

create index if not exists harusi_sms_sender_ids_channel_idx
  on public.harusi_sms_sender_ids (channel, is_active);

-- 3) Global API token (add yours manually)
insert into public.harusi_sms_settings (id, api_token)
values ('global', 'YOUR_NOTIFY_AFRICA_API_TOKEN_HERE')
on conflict (id) do update set api_token = excluded.api_token;

-- 4) Example sender IDs — change to your real values
insert into public.harusi_sms_sender_ids (sender_id, label, channel, is_active)
values
  ('137', 'SMS Default', 'sms', true),
  ('HARUSI_WA', 'WhatsApp Default', 'whatsapp', true)
on conflict (sender_id, channel) do update
  set label = excluded.label, is_active = excluded.is_active;

-- 5) RLS: app only reads senders (you manage rows in dashboard)
alter table public.harusi_sms_sender_ids enable row level security;

drop policy if exists "Authenticated users manage sender IDs" on public.harusi_sms_sender_ids;
drop policy if exists "Authenticated users read sender IDs" on public.harusi_sms_sender_ids;

create policy "Authenticated users read sender IDs"
  on public.harusi_sms_sender_ids
  for select
  to authenticated
  using (is_active = true);
