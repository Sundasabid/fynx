-- Penny voice-transaction mirror table.
--
-- This is a secondary mirror of voice-sourced transactions — the app's
-- actual source of truth is Firestore (Firebase Auth + Firestore security
-- rules already cover that). This table exists because Penny's Supabase
-- integration was set up per an explicit choice to keep Supabase in the
-- loop, not because the app reads from it.
--
-- Row Level Security is enabled with NO policies, i.e. deny-all for the
-- anon/authenticated Postgres roles. Penny doesn't use Supabase Auth (it
-- authenticates with Firebase), so there's no `auth.uid()` to write
-- meaningful RLS policies against — the only way to reach this table is
-- through the log-voice-transaction Edge Function, which uses the
-- service-role key (bypasses RLS by design). Do NOT grant direct
-- table access to anon/authenticated roles — that would let anyone
-- holding the app's public anon key read or write every user's rows.

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  firebase_uid text not null,
  amount numeric not null check (amount > 0),
  merchant_or_payee text,
  category text,
  payment_method text,
  transaction_type text not null default 'debit' check (transaction_type in ('credit', 'debit')),
  date timestamptz not null default now(),
  notes text,
  transcript text,
  source text not null default 'voice',
  extraction_confidence numeric,
  created_at timestamptz not null default now()
);

create index if not exists transactions_firebase_uid_idx on public.transactions (firebase_uid);

alter table public.transactions enable row level security;
-- Intentionally no policies: only the service-role key (used by the
-- log-voice-transaction Edge Function) can read/write this table.
