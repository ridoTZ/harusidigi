-- Run after harusi_sms_settings exists. Creates sender list and moves legacy sender_id.

create table if not exists public.harusi_sms_sender_ids (
  id uuid default gen_random_uuid() primary key,
  sender_id text not null,
  label text,
  is_active boolean not null default true,
  created_at timestamptz default now(),
  constraint harusi_sms_sender_ids_sender_id_key unique (sender_id)
);

insert into public.harusi_sms_sender_ids (sender_id, label)
select distinct trim(sender_id), 'Default'
from public.harusi_sms_settings
where sender_id is not null
  and trim(sender_id) <> ''
on conflict (sender_id) do nothing;

alter table public.harusi_sms_settings
  drop column if exists sender_id;

alter table public.harusi_sms_sender_ids enable row level security;

drop policy if exists "Authenticated users manage sender IDs" on public.harusi_sms_sender_ids;

create policy "Authenticated users manage sender IDs"
  on public.harusi_sms_sender_ids
  for all
  to authenticated
  using (true)
  with check (true);
