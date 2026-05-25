-- Run in Supabase SQL Editor (one template per event).
create table if not exists public.harusi_sms_templates (
  id uuid default gen_random_uuid() primary key,
  event_id uuid not null references public.harusi_events (id) on delete cascade,
  template_body text not null default '',
  whatsapp_template_body text not null default '',
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint harusi_sms_templates_event_id_key unique (event_id)
);

create index if not exists harusi_sms_templates_event_id_idx
  on public.harusi_sms_templates (event_id);

alter table public.harusi_sms_templates enable row level security;

-- Adjust policies to match your harusi_events RLS (example: event creator).
create policy "Users manage SMS templates for own events"
  on public.harusi_sms_templates
  for all
  using (
    exists (
      select 1
      from public.harusi_events e
      where e.id = harusi_sms_templates.event_id
        and e.creator_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1
      from public.harusi_events e
      where e.id = harusi_sms_templates.event_id
        and e.creator_id = auth.uid()
    )
  );
