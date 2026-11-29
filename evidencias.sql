begin;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values ('score-evidence','score-evidence',false,5242880,array['image/jpeg','image/png','application/pdf']) on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists score_evidence_read on storage.objects;
create policy score_evidence_read on storage.objects for select to authenticated using(bucket_id='score-evidence' and exists(select 1 from public.score_users where id=auth.uid()));
drop policy if exists score_evidence_insert on storage.objects;
create policy score_evidence_insert on storage.objects for insert to authenticated with check(bucket_id='score-evidence' and (storage.foldername(name))[1]=auth.uid()::text and exists(select 1 from public.score_users where id=auth.uid()));
commit;
