-- Retriva: remaining live advisor findings after 0013.
--
-- Security:
--   * Move current_workspace_ids() out of the exposed public schema so it
--     cannot be called via /rest/v1/rpc by anon or authenticated.
--   * Pin set_updated_at() search_path.
-- Performance:
--   * Recreate every RLS policy with (select auth.uid()) / helper subqueries.
--   * Add covering indexes for the unindexed foreign keys the advisor listed.
--
-- Apply after 0013. Idempotent: safe to re-run.
-- documents_processing_lock_idx is left in place (advisor unused-index INFO).

-- ---------------------------------------------------------------------------
-- 1. Private helper. Policies still need EXECUTE; PostgREST does not expose
--    the private schema, so /rpc cannot reach it.
-- ---------------------------------------------------------------------------

create schema if not exists private;

revoke all on schema private from public;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on schema private from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant usage on schema private to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant usage on schema private to service_role';
  end if;
end $$;

create or replace function private.current_workspace_ids()
returns setof uuid
language sql
security definer
stable
set search_path = ''
as $$
  select id
  from public.workspaces
  where owner_id = (select auth.uid());
$$;

revoke all on function private.current_workspace_ids() from public;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function private.current_workspace_ids() from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function private.current_workspace_ids() to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant execute on function private.current_workspace_ids() to service_role';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Recreate policies against the private helper. workspaces policies wrap
--    auth.uid() so the live auth_rls_initplan finding clears even if 0013
--    was not applied yet.
-- ---------------------------------------------------------------------------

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

drop policy if exists "knowledge_bases_select_own" on public.knowledge_bases;
create policy "knowledge_bases_select_own"
  on public.knowledge_bases for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "knowledge_bases_insert_own" on public.knowledge_bases;
create policy "knowledge_bases_insert_own"
  on public.knowledge_bases for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "knowledge_bases_update_own" on public.knowledge_bases;
create policy "knowledge_bases_update_own"
  on public.knowledge_bases for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "knowledge_bases_delete_own" on public.knowledge_bases;
create policy "knowledge_bases_delete_own"
  on public.knowledge_bases for delete
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "documents_select_own" on public.documents;
create policy "documents_select_own"
  on public.documents for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "documents_insert_own" on public.documents;
create policy "documents_insert_own"
  on public.documents for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "documents_update_own" on public.documents;
create policy "documents_update_own"
  on public.documents for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "documents_delete_own" on public.documents;
create policy "documents_delete_own"
  on public.documents for delete
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "chunks_select_own" on public.chunks;
create policy "chunks_select_own"
  on public.chunks for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "chunks_insert_own" on public.chunks;
create policy "chunks_insert_own"
  on public.chunks for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "chunks_update_own" on public.chunks;
create policy "chunks_update_own"
  on public.chunks for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "chunks_delete_own" on public.chunks;
create policy "chunks_delete_own"
  on public.chunks for delete
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "processing_runs_select_own" on public.processing_runs;
create policy "processing_runs_select_own"
  on public.processing_runs for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "processing_runs_insert_own" on public.processing_runs;
create policy "processing_runs_insert_own"
  on public.processing_runs for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "conversations_select_own" on public.conversations;
create policy "conversations_select_own"
  on public.conversations for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "conversations_insert_own" on public.conversations;
create policy "conversations_insert_own"
  on public.conversations for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "conversations_update_own" on public.conversations;
create policy "conversations_update_own"
  on public.conversations for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "conversations_delete_own" on public.conversations;
create policy "conversations_delete_own"
  on public.conversations for delete
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "messages_select_own" on public.messages;
create policy "messages_select_own"
  on public.messages for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "messages_insert_own" on public.messages;
create policy "messages_insert_own"
  on public.messages for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "messages_update_own" on public.messages;
create policy "messages_update_own"
  on public.messages for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "citations_select_own" on public.citations;
create policy "citations_select_own"
  on public.citations for select
  to authenticated
  using (
    exists (
      select 1 from public.messages m
      where m.id = citations.message_id
        and m.workspace_id in (select private.current_workspace_ids())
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
        and m.workspace_id in (select private.current_workspace_ids())
    )
  );

drop policy if exists "retrieval_logs_select_own" on public.retrieval_logs;
create policy "retrieval_logs_select_own"
  on public.retrieval_logs for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "retrieval_logs_insert_own" on public.retrieval_logs;
create policy "retrieval_logs_insert_own"
  on public.retrieval_logs for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "rate_limit_counters_own" on public.rate_limit_counters;
drop policy if exists "rate_limit_counters_select_own" on public.rate_limit_counters;
create policy "rate_limit_counters_select_own"
  on public.rate_limit_counters for select
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "rate_limit_counters_insert_own" on public.rate_limit_counters;
create policy "rate_limit_counters_insert_own"
  on public.rate_limit_counters for insert
  to authenticated
  with check (workspace_id in (select private.current_workspace_ids()));

drop policy if exists "rate_limit_counters_update_own" on public.rate_limit_counters;
create policy "rate_limit_counters_update_own"
  on public.rate_limit_counters for update
  to authenticated
  using (workspace_id in (select private.current_workspace_ids()))
  with check (workspace_id in (select private.current_workspace_ids()));

-- Storage policies also called the public helper.
do $$
begin
  if to_regclass('storage.objects') is null then
    return;
  end if;

  execute 'drop policy if exists "documents_bucket_select_own" on storage.objects';
  execute $p$
    create policy "documents_bucket_select_own"
      on storage.objects for select
      using (
        bucket_id = 'documents'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "documents_bucket_insert_own" on storage.objects';
  execute $p$
    create policy "documents_bucket_insert_own"
      on storage.objects for insert
      with check (
        bucket_id = 'documents'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "documents_bucket_update_own" on storage.objects';
  execute $p$
    create policy "documents_bucket_update_own"
      on storage.objects for update
      using (
        bucket_id = 'documents'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
      with check (
        bucket_id = 'documents'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "documents_bucket_delete_own" on storage.objects';
  execute $p$
    create policy "documents_bucket_delete_own"
      on storage.objects for delete
      using (
        bucket_id = 'documents'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "avatars_bucket_insert_own" on storage.objects';
  execute $p$
    create policy "avatars_bucket_insert_own"
      on storage.objects for insert
      with check (
        bucket_id = 'avatars'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "avatars_bucket_update_own" on storage.objects';
  execute $p$
    create policy "avatars_bucket_update_own"
      on storage.objects for update
      using (
        bucket_id = 'avatars'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
      with check (
        bucket_id = 'avatars'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;

  execute 'drop policy if exists "avatars_bucket_delete_own" on storage.objects';
  execute $p$
    create policy "avatars_bucket_delete_own"
      on storage.objects for delete
      using (
        bucket_id = 'avatars'
        and (storage.foldername(name))[2]::uuid in (select private.current_workspace_ids())
      )
  $p$;
end $$;

drop function if exists public.current_workspace_ids();

-- ---------------------------------------------------------------------------
-- 3. Pin trigger function search_path (advisor 0011).
-- ---------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = pg_catalog.now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Covering indexes for unindexed foreign keys.
-- ---------------------------------------------------------------------------

create index if not exists chunks_kb_workspace_idx
  on public.chunks (knowledge_base_id, workspace_id);

create index if not exists citations_chunk_id_idx
  on public.citations (chunk_id);

create index if not exists citations_document_id_idx
  on public.citations (document_id);

create index if not exists conversations_kb_workspace_idx
  on public.conversations (knowledge_base_id, workspace_id);

create index if not exists documents_kb_workspace_idx
  on public.documents (knowledge_base_id, workspace_id);

create index if not exists retrieval_logs_conversation_id_idx
  on public.retrieval_logs (conversation_id);

create index if not exists retrieval_logs_message_id_idx
  on public.retrieval_logs (message_id);
