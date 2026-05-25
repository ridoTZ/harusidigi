-- NexSMS / NextSMS Messaging Service API V2
-- Docs: https://documenter.getpostman.com/view/1679195/2sAYkDP1XN
--
-- Auth: Authorization: Bearer YOUR_TOKEN  (token ONLY — not api_key:secret_key)
-- Base: https://messaging-service.co.tz
-- Send: POST /api/sms/v2/text/single

-- Ensure settings table exists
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

-- Paste your Bearer token from NexSMS Postman docs → Authorization
-- (Generate token in the Authorization section of the API docs / dashboard)
update public.harusi_sms_settings
set
  api_token = 'PASTE_YOUR_NEXSMS_BEARER_TOKEN_HERE',
  updated_at = now()
where id = 'global';

-- Sender IDs (maps to "from" in API) — channel sms or whatsapp in your app UI
-- insert into public.harusi_sms_sender_ids (sender_id, label, channel, is_active)
-- values ('YOURBRAND', 'Main', 'sms', true);
