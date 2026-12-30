-- Turn on Row Level Security on every table in the public schema, with NO policies.
--
-- Why: the site only talks to Supabase from the server (Astro API routes + admin) with the
-- SECRET key, which bypasses RLS. Nothing in the browser uses Supabase. With RLS on and no
-- policies, the public (publishable/anon) key can no longer read bookings, customer data or
-- payment_config, nor change prices or schedules.
--
-- ⚠️ ORDER MATTERS: run this ONLY after Vercel's SUPABASE_SERVICE_ROLE_KEY holds the secret
-- key (sb_secret_… or the legacy service_role JWT) and the site has been redeployed.
-- If the site still uses the publishable key, booking will stop working until you swap it.
--
-- Run in the Supabase SQL editor. Safe to re-run.

-- 1) Before: which tables have RLS off, and which policies exist (keep this output as a record)
select c.relname as table_name, c.relrowsecurity as rls_enabled
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by 1;

select tablename, policyname, roles, cmd from pg_policies where schemaname = 'public' order by 1, 2;

-- 2) Drop every existing policy in public (the app needs none) and enable RLS on all tables
do $$
declare r record;
begin
  for r in select tablename, policyname from pg_policies where schemaname = 'public' loop
    execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
  end loop;

  for r in
    select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind in ('r', 'p')
  loop
    execute format('alter table public.%I enable row level security', r.relname);
  end loop;
end $$;

-- 3) After: every row should say rls_enabled = true, and there should be 0 policies
select c.relname as table_name, c.relrowsecurity as rls_enabled
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by 1;

select count(*) as policies_left from pg_policies where schemaname = 'public';

-- Rollback (only if something breaks and you need the old behaviour back immediately):
-- do $$ declare r record; begin
--   for r in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
--            where n.nspname = 'public' and c.relkind in ('r','p') loop
--     execute format('alter table public.%I disable row level security', r.relname);
--   end loop; end $$;
