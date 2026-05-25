-- Beem Messaging API V2 uses API Key + Secret Key with Basic auth (NOT Bearer).
-- Run in Supabase SQL Editor.

alter table public.harusi_sms_settings
  add column if not exists api_key text not null default '';

alter table public.harusi_sms_settings
  add column if not exists secret_key text not null default '';

-- Optional: migrate old api_token if you stored "key:secret" in one field
update public.harusi_sms_settings
set
  api_key = split_part(api_token, ':', 1),
  secret_key = substring(api_token from position(':' in api_token) + 1)
where id = 'global'
  and api_token is not null
  and api_token like '%:%'
  and (api_key is null or api_key = '')
  and (secret_key is null or secret_key = '');

-- Set your real Beem credentials (from beem.africa → Profile → Authentication Information)
update public.harusi_sms_settings
set
  api_key = 'PASTE_YOUR_API_KEY',
  secret_key = 'PASTE_YOUR_SECRET_KEY',
  updated_at = now()
where id = 'global';
