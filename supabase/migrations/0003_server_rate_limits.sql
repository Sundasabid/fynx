-- Server-controlled, per-user rate limiting for Edge Functions.
--
-- Why Postgres and not Firestore: the existing Gemini limiter stores its
-- counter at users/{uid}/_rateLimits/..., which firestore.rules leaves
-- client-writable (the open /users/{uid}/{subcollection}/** rule), so a
-- user can delete their own counter and reset the limit. These counters
-- live somewhere no client credential can reach at all:
--
--   * The table is in the `private` schema, which is NOT in the Data API's
--     exposed schemas (public, graphql_public), so PostgREST can't address
--     it. RLS is enabled with no policies and every privilege is revoked
--     from anon/authenticated as a second layer.
--   * The only way to change a counter is public.consume_rate_limit(),
--     which is SECURITY DEFINER and EXECUTE-able by service_role only.
--     Edge Functions call it with SUPABASE_SERVICE_ROLE_KEY (injected by
--     the Supabase runtime, never shipped in the app). The public anon key
--     in the app bundle gets "permission denied".
--
-- Apply once (Supabase Dashboard -> SQL Editor, or `npx supabase db push`).
-- Contains no secrets or placeholders. Until it is applied, functions that
-- depend on it fail closed with HTTP 503 (they never skip the limit).

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.rate_limits (
  subject        text        not null,  -- Firebase uid
  bucket         text        not null,  -- e.g. 'voice_extract:hour'
  window_start   timestamptz not null,
  request_count  integer     not null check (request_count >= 0),
  primary key (subject, bucket)
);

alter table private.rate_limits enable row level security;
revoke all on table private.rate_limits from public, anon, authenticated;

-- Atomically records one request against (subject, bucket) and reports
-- whether it is within p_max requests per fixed window of
-- p_window_seconds. A single INSERT ... ON CONFLICT DO UPDATE takes the row
-- lock, so concurrent requests from the same user cannot both slip under
-- the limit (no read-then-write race).
create or replace function public.consume_rate_limit(
  p_subject        text,
  p_bucket         text,
  p_max            integer,
  p_window_seconds integer
)
returns table (allowed boolean, remaining integer, retry_after_seconds integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_now    timestamptz := now();
  v_window interval;
  v_start  timestamptz;
  v_count  integer;
begin
  if p_subject is null or length(p_subject) = 0 or length(p_subject) > 128
     or p_bucket is null or length(p_bucket) = 0 or length(p_bucket) > 64
     or p_max is null or p_max < 1
     or p_window_seconds is null or p_window_seconds < 1 then
    raise exception 'consume_rate_limit: invalid arguments';
  end if;

  v_window := make_interval(secs => p_window_seconds);

  insert into private.rate_limits as rl (subject, bucket, window_start, request_count)
  values (p_subject, p_bucket, v_now, 1)
  on conflict (subject, bucket) do update set
    window_start  = case when rl.window_start + v_window <= v_now
                         then v_now else rl.window_start end,
    -- Capped at p_max + 1 so rejected retries can't grow it without bound.
    request_count = case when rl.window_start + v_window <= v_now
                         then 1 else least(rl.request_count + 1, p_max + 1) end
  returning rl.window_start, rl.request_count into v_start, v_count;

  allowed   := v_count <= p_max;
  remaining := greatest(p_max - v_count, 0);
  retry_after_seconds := case
    when v_count <= p_max then 0
    else greatest(ceil(extract(epoch from (v_start + v_window - v_now)))::integer, 1)
  end;
  return next;
end;
$$;

revoke all on function public.consume_rate_limit(text, text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.consume_rate_limit(text, text, integer, integer)
  to service_role;
