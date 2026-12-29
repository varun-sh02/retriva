-- Retriva: close the public-schema RLS gap flagged by the Supabase security
-- advisor (lint 0013_rls_disabled_in_public).
--
-- Application tables already enable RLS in 0002–0010. The remaining public
-- table created by this repo is `schema_migrations`, which
-- `scripts/run-migrations.ts` creates with no RLS. This migration:
--   1. Enables RLS on every ordinary table currently in `public` (covers
--      schema_migrations and any table that was created without RLS).
--   2. Recreates least-privilege policies for the session-bound client
--      (`authenticated` + workspace ownership). Anonymous/`anon` callers get
--      no policies: the public widget uses the secret-key client, which
--      bypasses RLS.
--   3. Revokes Data API grants that the app does not need.
--
-- Idempotent: safe to re-run.

-- ---------------------------------------------------------------------------
-- 1. Enable RLS on every public table
-- ---------------------------------------------------------------------------

do $$
declare
  rec record;
begin
  for rec in
    select c.relname as table_name
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
  loop
    execute format('alter table public.%I enable row level security', rec.table_name);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Harden the shared workspace helper used by descendant policies
-- ---------------------------------------------------------------------------

create or replace function public.current_workspace_ids()
returns setof uuid
language sql
security definer
stable
set search_path = public
as $$
  select id from public.workspaces where owner_id = (select auth.uid());
$$;

revoke all on function public.current_workspace_ids() from public;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function public.current_workspace_ids() from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function public.current_workspace_ids() to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant execute on function public.current_workspace_ids() to service_role';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 3. Least-privilege policies matching real access
--    Session-bound server client = authenticated role + auth.uid().
--    Browser/anon client never reads or writes these tables.
--    Public widget / health / maintenance use the secret-key client (bypasses RLS).
-- ---------------------------------------------------------------------------

-- workspaces: owner can read, create, and rename their own workspace.
drop policy if exists "workspaces_select_own" on public.workspaces;
create policy "workspaces_select_own"
  on public.workspaces for select
  to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists "workspaces_insert_own" on public.workspaces;
create policy "workspaces_insert_own"
  on public.workspaces for insert
  to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "workspaces_update_own" on public.workspaces;
create policy "workspaces_update_own"
  on public.workspaces for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- knowledge_bases
drop policy if exists "knowledge_bases_select_own" on public.knowledge_bases;
create policy "knowledge_bases_select_own"
  on public.knowledge_bases for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "knowledge_bases_insert_own" on public.knowledge_bases;
create policy "knowledge_bases_insert_own"
  on public.knowledge_bases for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "knowledge_bases_update_own" on public.knowledge_bases;
create policy "knowledge_bases_update_own"
  on public.knowledge_bases for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "knowledge_bases_delete_own" on public.knowledge_bases;
create policy "knowledge_bases_delete_own"
  on public.knowledge_bases for delete
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

-- documents
drop policy if exists "documents_select_own" on public.documents;
create policy "documents_select_own"
  on public.documents for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "documents_insert_own" on public.documents;
create policy "documents_insert_own"
  on public.documents for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "documents_update_own" on public.documents;
create policy "documents_update_own"
  on public.documents for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "documents_delete_own" on public.documents;
create policy "documents_delete_own"
  on public.documents for delete
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

-- chunks
drop policy if exists "chunks_select_own" on public.chunks;
create policy "chunks_select_own"
  on public.chunks for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "chunks_insert_own" on public.chunks;
create policy "chunks_insert_own"
  on public.chunks for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "chunks_update_own" on public.chunks;
create policy "chunks_update_own"
  on public.chunks for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "chunks_delete_own" on public.chunks;
create policy "chunks_delete_own"
  on public.chunks for delete
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

-- processing_runs: append-only ingestion audit
drop policy if exists "processing_runs_select_own" on public.processing_runs;
create policy "processing_runs_select_own"
  on public.processing_runs for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "processing_runs_insert_own" on public.processing_runs;
create policy "processing_runs_insert_own"
  on public.processing_runs for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

-- conversations
drop policy if exists "conversations_select_own" on public.conversations;
create policy "conversations_select_own"
  on public.conversations for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "conversations_insert_own" on public.conversations;
create policy "conversations_insert_own"
  on public.conversations for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "conversations_update_own" on public.conversations;
create policy "conversations_update_own"
  on public.conversations for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "conversations_delete_own" on public.conversations;
create policy "conversations_delete_own"
  on public.conversations for delete
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

-- messages: no delete policy — rows leave with the parent conversation
drop policy if exists "messages_select_own" on public.messages;
create policy "messages_select_own"
  on public.messages for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "messages_insert_own" on public.messages;
create policy "messages_insert_own"
  on public.messages for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "messages_update_own" on public.messages;
create policy "messages_update_own"
  on public.messages for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

-- citations: scoped through the parent message
drop policy if exists "citations_select_own" on public.citations;
create policy "citations_select_own"
  on public.citations for select
  to authenticated
  using (
    exists (
      select 1 from public.messages m
      where m.id = citations.message_id
        and m.workspace_id in (select public.current_workspace_ids())
    )
  );

drop policy if exists "citations_insert_own" on public.citations;
create policy "citations_insert_own"
  on public.citations for insert
  to authenticated
  with check (
    exists (
      select 1 from public.messages m
      where m.id = citations.message_id
        and m.workspace_id in (select public.current_workspace_ids())
    )
  );

-- retrieval_logs: append-only, never returned to the browser
drop policy if exists "retrieval_logs_select_own" on public.retrieval_logs;
create policy "retrieval_logs_select_own"
  on public.retrieval_logs for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "retrieval_logs_insert_own" on public.retrieval_logs;
create policy "retrieval_logs_insert_own"
  on public.retrieval_logs for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

-- rate_limit_counters: session-bound chat increments the caller's own row.
-- Public widget rate limits use the secret-key client.
drop policy if exists "rate_limit_counters_own" on public.rate_limit_counters;
drop policy if exists "rate_limit_counters_select_own" on public.rate_limit_counters;
create policy "rate_limit_counters_select_own"
  on public.rate_limit_counters for select
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "rate_limit_counters_insert_own" on public.rate_limit_counters;
create policy "rate_limit_counters_insert_own"
  on public.rate_limit_counters for insert
  to authenticated
  with check (workspace_id in (select public.current_workspace_ids()));

drop policy if exists "rate_limit_counters_update_own" on public.rate_limit_counters;
create policy "rate_limit_counters_update_own"
  on public.rate_limit_counters for update
  to authenticated
  using (workspace_id in (select public.current_workspace_ids()))
  with check (workspace_id in (select public.current_workspace_ids()));

-- schema_migrations: CLI/script ledger only. RLS on, no anon/authenticated
-- policies. The migration runner connects as the database owner and is not
-- subject to RLS unless FORCE ROW LEVEL SECURITY is set (it is not).

-- ---------------------------------------------------------------------------
-- 4. Grants: Data API roles keep only what the session-bound client uses.
--    anon has no table access — the browser client is auth-only.
-- ---------------------------------------------------------------------------

do $$
declare
  app_table text;
  api_role text;
begin
  foreach api_role in array array['anon', 'authenticated']
  loop
    if not exists (select 1 from pg_roles where rolname = api_role) then
      continue;
    end if;

    foreach app_table in array array[
      'workspaces',
      'knowledge_bases',
      'documents',
      'chunks',
      'processing_runs',
      'conversations',
      'messages',
      'citations',
      'retrieval_logs',
      'rate_limit_counters'
    ]
    loop
      if to_regclass('public.' || app_table) is not null then
        execute format('revoke all on table public.%I from %I', app_table, api_role);
      end if;
    end loop;

    if to_regclass('public.knowledge_base_stats') is not null then
      execute format('revoke all on table public.knowledge_base_stats from %I', api_role);
    end if;

    if to_regclass('public.schema_migrations') is not null then
      execute format('revoke all on table public.schema_migrations from %I', api_role);
    end if;
  end loop;

  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant select, insert, update on table public.workspaces to authenticated;
    grant select, insert, update, delete on table public.knowledge_bases to authenticated;
    grant select, insert, update, delete on table public.documents to authenticated;
    grant select, insert, update, delete on table public.chunks to authenticated;
    grant select, insert on table public.processing_runs to authenticated;
    grant select, insert, update, delete on table public.conversations to authenticated;
    grant select, insert, update on table public.messages to authenticated;
    grant select, insert on table public.citations to authenticated;
    grant select, insert on table public.retrieval_logs to authenticated;
    grant select, insert, update on table public.rate_limit_counters to authenticated;
    grant select on table public.knowledge_base_stats to authenticated;
  end if;
end $$;

do $$
begin
  if to_regclass('public.schema_migrations') is not null then
    execute 'revoke all on table public.schema_migrations from public';
  end if;
end $$;
