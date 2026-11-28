-- Execute no SQL Editor do Supabase. Não habilite cadastro público.
begin;
create table public.score_users (
 id uuid primary key references auth.users(id) on delete cascade,
 name text not null,
 role text not null check(role in ('admin','leader'))
);
alter table public.score_users enable row level security;
create policy own_profile on public.score_users for select to authenticated using (id=auth.uid());
create table public.score_state (
 id integer primary key check(id=1),
 version bigint not null default 0,
 data jsonb not null
);
insert into public.score_state(id,data) values (1,'{"people":[],"logs":[],"feedback":[],"types":[{"name":"Iniciativa","points":10},{"name":"Organização 5S","points":5},{"name":"Treinamento de novatos","points":5},{"name":"Atraso injustificado","points":-5},{"name":"Descumprimento de BPF","points":-15},{"name":"Descumprimento de segurança","points":-20}]}'::jsonb);
alter table public.score_state enable row level security;
create policy members_read on public.score_state for select to authenticated using (exists(select 1 from public.score_users where id=auth.uid()));
revoke all on public.score_state from anon,authenticated;
grant select on public.score_state to authenticated;
revoke all on public.score_users from anon,authenticated;
grant select on public.score_users to authenticated;
create function public.score_save(expected bigint, next_data jsonb) returns bigint
language plpgsql security definer set search_path='' as $$
declare u public.score_users%rowtype; old public.score_state%rowtype; k text; i integer; item jsonb;
begin
 select * into u from public.score_users where id=auth.uid();
 if not found then raise exception 'Acesso negado'; end if;
 select * into old from public.score_state where id=1 for update;
 if old.version<>expected then raise exception 'Conflito: atualize a página'; end if;
 foreach k in array array['people','logs','feedback','types'] loop
 if jsonb_typeof(next_data->k) is distinct from 'array' then raise exception 'Dados inválidos'; end if;
 end loop;
 if u.role='leader' then
 if next_data->'types' is distinct from old.data->'types' then raise exception 'Somente administrador'; end if;
 foreach k in array array['people','logs','feedback'] loop
 if jsonb_array_length(next_data->k)<jsonb_array_length(old.data->k) then raise exception 'Somente administrador'; end if;
 for i in 0..jsonb_array_length(old.data->k)-1 loop
 if next_data->k->i is distinct from old.data->k->i then raise exception 'Somente administrador'; end if;
 end loop;
 end loop;
 for i in jsonb_array_length(old.data->'logs')..jsonb_array_length(next_data->'logs')-1 loop
 item:=next_data->'logs'->i;
 if item->>'author' is distinct from u.name or item->>'voided' is distinct from 'false' or not exists(select 1 from jsonb_array_elements(old.data->'types') t where t->>'name'=item->>'type' and t->'points'=item->'points') or not exists(select 1 from jsonb_array_elements(next_data->'people') p where p->>'id'=item->>'id' and coalesce(p->>'inactive','false')='false') or length(trim(coalesce(item->>'reason','')))=0 then raise exception 'Ocorrência inválida'; end if;
 end loop;
 end if;
 update public.score_state set data=next_data,version=version+1 where id=1;
 return old.version+1;
end $$;
revoke all on function public.score_save(bigint,jsonb) from public,anon;
grant execute on function public.score_save(bigint,jsonb) to authenticated;
commit;
-- Depois de criar usuários em Authentication > Users, execute separadamente:
-- insert into public.score_users(id,name,role) select id,'Administrador','admin' from auth.users where email='SEU_EMAIL';
