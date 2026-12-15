-- 118: aprovacao profissional pelo administrador + online do proprio perfil
-- Funcoes de servidor (security definer). Somente teste.
-- Aprovacao: somente admin ativo, transicao auditada em
-- analise_profissional + auditoria. Sem autoaprovacao pelo app:
-- perfil nasce em_analise (116) e situacao_aprovacao e campo
-- protegido (095); so esta funcao, com eh_admin(), altera.
begin;

create or replace function public.aprovar_profissional(p_profissional_id uuid, p_justificativa text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid; v_prof public.perfil_profissional%rowtype; v_analise uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select id into v_admin from public.admin_usuario
    where auth_user_id = auth.uid() and papel = 'administrador' and ativo;
  select * into v_prof from public.perfil_profissional where id = p_profissional_id for update;
  if not found then raise exception 'profissional_nao_encontrado'; end if;
  if v_prof.situacao_aprovacao = 'aprovado' then
    return jsonb_build_object('perfil_profissional_id', v_prof.id,
      'situacao_aprovacao', 'aprovado', 'repetida', true);
  end if;
  if v_prof.situacao_aprovacao <> 'em_analise' then
    raise exception 'situacao_nao_aprovavel: %', v_prof.situacao_aprovacao;
  end if;
  update public.perfil_profissional
    set situacao_aprovacao = 'aprovado', justificativa_situacao = p_justificativa
    where id = p_profissional_id;
  insert into public.analise_profissional (profissional_id, decisao, justificativa, decidido_por)
    values (p_profissional_id, 'aprovado', p_justificativa, v_admin)
    returning id into v_analise;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade, entidade_id, resumo_antes, resumo_depois, origem)
    values ('admin', v_admin, 'aprovar_profissional', 'perfil_profissional', p_profissional_id,
      jsonb_build_object('situacao_aprovacao', v_prof.situacao_aprovacao),
      jsonb_build_object('situacao_aprovacao', 'aprovado', 'analise_id', v_analise),
      'funcao_servidor');
  return jsonb_build_object('perfil_profissional_id', p_profissional_id,
    'situacao_aprovacao', 'aprovado', 'analise_id', v_analise);
end $$;

-- Online/offline: somente o proprio profissional aprovado.
create or replace function public.definir_online_profissional(p_online boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if p_online and not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado';
  end if;
  update public.perfil_profissional set online = p_online where id = v_prof;
  insert into public.presenca_profissional (profissional_id, online, atualizado_em)
    values (v_prof, p_online, now())
    on conflict (profissional_id) do update set online = excluded.online, atualizado_em = now();
  return jsonb_build_object('perfil_profissional_id', v_prof, 'online', p_online);
end $$;

revoke all on function public.aprovar_profissional(uuid, text) from public, anon;
revoke all on function public.definir_online_profissional(boolean) from public, anon;
grant execute on function public.aprovar_profissional(uuid, text) to authenticated;
grant execute on function public.definir_online_profissional(boolean) to authenticated;

commit;
