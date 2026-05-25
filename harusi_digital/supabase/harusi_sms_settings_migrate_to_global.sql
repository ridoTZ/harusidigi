-- Run if harusi_sms_settings already exists with event_id or creator_id.

-- Keep one row: prefer non-empty credentials, else most recent.
create table if not exists public.harusi_sms_settings_new (
  id text primary key default 'global',
  api_token text not null default '',
  sender_id text not null default '',
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint harusi_sms_settings_singleton check (id = 'global')
);

insert into public.harusi_sms_settings_new (id, api_token, sender_id, updated_at)
select
  'global',
  coalesce(
    (select api_token from public.harusi_sms_settings
     where api_token is not null and trim(api_token) <> ''
     order by updated_at desc nulls last limit 1),
    ''
  ),
  coalesce(
    (select sender_id from public.harusi_sms_settings
     where sender_id is not null and trim(sender_id) <> ''
     order by updated_at desc nulls last limit 1),
    ''
  ),
  now()
where exists (select 1 from information_schema.tables where table_name = 'harusi_sms_settings');

drop table if exists public.harusi_sms_settings cascade;
alter table public.harusi_sms_settings_new rename to harusi_sms_settings;

alter table public.harusi_sms_settings enable row level security;

drop policy if exists "Users manage own SMS settings" on public.harusi_sms_settings;
drop policy if exists "Users manage SMS settings for own events" on public.harusi_sms_settings;
drop policy if exists "Authenticated users manage global SMS settings" on public.harusi_sms_settings;

create policy "Authenticated users manage global SMS settings"
  on public.harusi_sms_settings
  for all
  to authenticated
  using (id = 'global')
  with check (id = 'global');
