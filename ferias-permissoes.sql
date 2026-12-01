begin;
create or replace function public.score_save(expected bigint, next_data jsonb) returns bigint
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
 if next_data->'vacLimits' is distinct from old.data->'vacLimits' then raise exception 'Somente administrador pode alterar limites de férias'; end if;
 if next_data->'vacations' is distinct from old.data->'vacations' then raise exception 'Somente administrador pode alterar férias'; end if;
 if next_data->'teams' is distinct from old.data->'teams' then raise exception 'Somente administrador pode alterar equipes'; end if;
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

commit;
