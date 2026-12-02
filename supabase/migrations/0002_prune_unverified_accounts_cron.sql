-- Schedules the prune-unverified-accounts Edge Function to run daily,
-- replacing the Firebase onSchedule trigger this app can't deploy without
-- the Blaze plan (see functions/index.js:pruneUnverifiedAccounts and
-- supabase/functions/prune-unverified-accounts/index.ts).
--
-- This file documents the setup but is NOT meant to be applied verbatim —
-- it contains two placeholders that must be filled in with real values
-- before running, so no real secret ever gets committed to git:
--   <SUPABASE_ANON_KEY>  — from Project Settings -> API (public, same value
--                          already in this app's .env)
--   <CRON_SECRET>        — the same random string set via
--                          `npx supabase secrets set CRON_SECRET=...`
--
-- Run the filled-in version once in the Supabase Dashboard's SQL Editor
-- (Database -> Extensions must show pg_cron and pg_net available first;
-- enable them from that same Extensions page if needed).

create extension if not exists pg_cron with schema extensions;
create extension if not exists pg_net with schema extensions;

select cron.schedule(
  'prune-unverified-accounts-daily',
  '0 3 * * *', -- 03:00 UTC daily
  $$
  select net.http_post(
    url := 'https://swzmhxpebiwtojdximdk.functions.supabase.co/prune-unverified-accounts',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', '<SUPABASE_ANON_KEY>',
      'x-cron-secret', '<CRON_SECRET>'
    ),
    body := '{}'::jsonb
  );
  $$
);

-- To check it's registered: select * from cron.job;
-- To remove it later: select cron.unschedule('prune-unverified-accounts-daily');
