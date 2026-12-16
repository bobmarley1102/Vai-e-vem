-- 133: v17 lista pos-v16 (somente Supabase de teste, gratuito)
-- 1 finalizar fecha os dois lados (leitura sempre fresca + espera fechada)
-- 2/3 contrato novo aparece; admin aceita/recusa e libera limite
-- 4 nome/foto do cliente para o profissional designado
-- 5 espera para ao retomar para o destino (fim nunca passa da retomada)
-- 6 foto de perfil no cadastro/perfil (imagem reduzida, sem custo)
begin;

-- ===== 6) foto de perfil =====
alter table public.pessoa
  add column if not exists foto_perfil_data_url text;
alter table public.pessoa
  drop constraint if exists pessoa_foto_perfil_formato;
alter table public.pessoa
  add constraint pessoa_foto_perfil_formato check (
    foto_perfil_data_url is null
    or (length(foto_perfil_data_url) between 100 and 220000
        and foto_perfil_data_url like 'data:image/jpeg;base64,%'));

create or replace function public.salvar_minha_foto_perfil(
  p_foto_data_url text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
begin
  if auth.uid() is null or v_pessoa is null then
    raise exception 'perfil_necessario'; end if;
  if p_foto_data_url is not null and (
       length(p_foto_data_url) not between 100 and 220000
       or p_foto_data_url not like 'data:image/jpeg;base64,%') then
    raise exception 'foto_perfil_invalida'; end if;
  update public.pessoa
     set foto_perfil_data_url = p_foto_data_url, atualizado_em = now()
   where id = v_pessoa;
  return jsonb_build_object('foto_salva', p_foto_data_url is not null,
    'foto_perfil_data_url', p_foto_data_url);
end $$;

create or replace function public.minha_foto_perfil()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
begin
  if auth.uid() is null or v_pessoa is null then
    return jsonb_build_object('foto_perfil_data_url', null); end if;
  return jsonb_build_object('foto_perfil_data_url',
    (select foto_perfil_data_url from public.pessoa where id = v_pessoa));
end $$;

-- ===== 5) fechar espera: fim nunca depois de retomar/concluir/cancelar =====
create or replace function public.fechar_espera_v11(
  p_solicitacao_id uuid, p_quando timestamptz default now())
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_med public.medicao_espera%rowtype; v_sol public.solicitacao%rowtype;
  v_cfg jsonb := public.config_atual_v11('espera');
  v_cent_min integer := coalesce((v_cfg->>'centavos_por_minuto')::integer,50);
  v_seg integer; v_exc integer; v_valor bigint; v_gratis integer;
  v_fim timestamptz;
begin
  select * into v_med from public.medicao_espera
   where solicitacao_id = p_solicitacao_id for update;
  if not found then
    return jsonb_build_object('espera_valor_centavos', 0, 'sem_medicao', true);
  end if;
  if v_med.fim_em is not null then
    return jsonb_build_object('espera_valor_centavos',
      coalesce(v_med.valor_cobrado_centavos,0),
      'segundos_medidos', v_med.segundos_medidos,
      'segundos_excedentes', v_med.segundos_excedentes,
      'minutos_gratis', v_med.minutos_gratis,
      'inicio_em', v_med.inicio_em, 'fim_em', v_med.fim_em,
      'espera_encerrada', true, 'repetida', true);
  end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  v_gratis := coalesce(v_med.minutos_gratis,
    public.minutos_gratis_espera_v11(coalesce(v_med.espera_tipo, v_sol.espera_tipo)));
  -- A espera e so enquanto aguarda no local: ao iniciar o trajeto para o
  -- destino final (coletou_embarcou_em) ela para, mesmo se esta funcao
  -- for chamada depois (concluir/cancelar/repetir).
  v_fim := least(coalesce(p_quando, now()),
    coalesce(v_sol.coletou_embarcou_em, v_sol.concluida_em,
             v_sol.cancelada_em, coalesce(p_quando, now())));
  if v_fim < v_med.inicio_em then v_fim := v_med.inicio_em; end if;
  v_seg := greatest(0, floor(extract(epoch from (v_fim - v_med.inicio_em)))::integer);
  v_exc := greatest(0, v_seg - v_gratis * 60);
  v_valor := round(v_exc::numeric * v_cent_min / 60)::bigint;
  update public.medicao_espera set fim_em = v_fim, segundos_medidos = v_seg,
    segundos_excedentes = v_exc, minutos_gratis = v_gratis,
    valor_cobrado_centavos = v_valor, regra_versao = 17,
    espera_tipo = coalesce(espera_tipo, v_sol.espera_tipo)
   where solicitacao_id = p_solicitacao_id;
  if v_valor > 0 then
    update public.solicitacao set
      preco_final_centavos = preco_final_centavos + v_valor,
      valor_profissional_centavos = coalesce(valor_profissional_centavos,
        preco_final_centavos) + v_valor,
      espera_valor_centavos = v_valor, atualizado_em = now()
     where id = p_solicitacao_id;
  else
    update public.solicitacao set espera_valor_centavos = 0, atualizado_em = now()
     where id = p_solicitacao_id;
  end if;
  return jsonb_build_object('espera_valor_centavos', v_valor,
    'segundos_medidos', v_seg, 'segundos_excedentes', v_exc,
    'minutos_gratis', v_gratis, 'centavos_por_minuto', v_cent_min,
    'inicio_em', v_med.inicio_em, 'fim_em', v_fim,
    'espera_encerrada', true, 'repetida', false);
end $$;

-- ===== 4) detalhe com cliente/empresa/fotos e fim da espera =====
create or replace function public.detalhe_pedido_v12(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_base jsonb := public.acompanhamento_solicitacao(p_solicitacao_id);
  v_sol public.solicitacao%rowtype; v_med public.medicao_espera%rowtype;
  v_eh_prof boolean;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  select * into v_med from public.medicao_espera
   where solicitacao_id = p_solicitacao_id;
  v_eh_prof := v_sol.profissional_id is not null
    and v_sol.profissional_id = public.perfil_profissional_atual_id();
  return v_base || jsonb_build_object(
    'versao_rpc', 'v17',
    -- nome/foto do cliente: somente profissional designado ou admin
    'cliente_nome', case when v_eh_prof or public.eh_admin() then
      (select pe.nome from public.pessoa pe where pe.id = v_sol.solicitado_por)
      else null end,
    'cliente_foto_data_url', case when v_eh_prof or public.eh_admin() then
      (select pe.foto_perfil_data_url from public.pessoa pe
        where pe.id = v_sol.solicitado_por) else null end,
    'empresa_nome', (select e.razao_social from public.empresa e
      where e.id = v_sol.empresa_id),
    -- foto do profissional para o cliente confirmar quem chega
    'profissional_foto_data_url', (
      select pe.foto_perfil_data_url
        from public.perfil_profissional pr
        join public.pessoa pe on pe.id = pr.pessoa_id
       where pr.id = v_sol.profissional_id),
    'espera_inicio_em', v_med.inicio_em,
    'espera_fim_em', v_med.fim_em,
    'espera_encerrada', v_med.fim_em is not null
      or v_sol.situacao in ('em_andamento','concluida',
        'cancelada_solicitante','cancelada_profissional','expirada_sem_aceite'),
    'espera_segundos_medidos', case
      when v_med.fim_em is not null then v_med.segundos_medidos
      when v_sol.coletou_embarcou_em is not null and v_med.inicio_em is not null
        then greatest(0, floor(extract(epoch from
          (v_sol.coletou_embarcou_em - v_med.inicio_em)))::integer)
      else v_med.segundos_medidos end,
    'coletou_embarcou_em', v_sol.coletou_embarcou_em,
    'contrapropostas', case
      when v_sol.solicitado_por = public.pessoa_atual_id()
        or public.eh_admin()
      then coalesce((public.listar_contrapropostas(p_solicitacao_id)
                      ->'contrapropostas'), '[]'::jsonb)
      else '[]'::jsonb end,
    'eventos', (select coalesce(jsonb_agg(jsonb_build_object(
        'tipo_evento', tipo_evento, 'criado_em', criado_em)
        order by criado_em), '[]'::jsonb)
      from public.evento_solicitacao where solicitacao_id = p_solicitacao_id),
    'tracking', jsonb_build_object(
      'profissional_lat', v_base->'profissional_lat',
      'profissional_lng', v_base->'profissional_lng',
      'profissional_posicao_em', v_base->'profissional_posicao_em',
      'profissional_posicao_idade_s', v_base->'profissional_posicao_idade_s',
      'distancia_profissional_retirada_m',
        v_base->'distancia_profissional_retirada_m',
      'profissional_nome', v_base->'profissional_nome',
      'profissional_placa', v_base->'profissional_placa'));
end $$;

-- ===== 1/4) listas frescas com nome do cliente para o profissional =====
create or replace function public.minhas_solicitacoes_v17()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_base jsonb := public.minhas_solicitacoes();
  v_prof uuid := public.perfil_profissional_atual_id();
begin
  return jsonb_build_object('solicitacoes', coalesce((
    select jsonb_agg(x || jsonb_build_object(
        'cliente_nome', case
          when (x->>'sou_profissional')::boolean or public.eh_admin() then
            (select pe.nome from public.solicitacao s
               join public.pessoa pe on pe.id = s.solicitado_por
              where s.id = (x->>'solicitacao_id')::uuid)
          else null end,
        'empresa_nome', (select e.razao_social from public.solicitacao s
               join public.empresa e on e.id = s.empresa_id
              where s.id = (x->>'solicitacao_id')::uuid))
        order by x->>'criada_em' desc)
      from jsonb_array_elements(coalesce(v_base->'solicitacoes','[]'::jsonb)) x),
    '[]'::jsonb), 'versao_rpc', 'v17');
end $$;

create or replace function public.listar_ofertas_profissional_v17()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_base jsonb := public.listar_ofertas_profissional();
begin
  return (v_base - 'ofertas') || jsonb_build_object(
    'ofertas', coalesce((
      select jsonb_agg(x || jsonb_build_object(
          'cliente_nome', (select pe.nome from public.solicitacao s
               join public.pessoa pe on pe.id = s.solicitado_por
              where s.id = (x->>'solicitacao_id')::uuid),
          'cliente_foto_data_url', (select pe.foto_perfil_data_url
               from public.solicitacao s
               join public.pessoa pe on pe.id = s.solicitado_por
              where s.id = (x->>'solicitacao_id')::uuid),
          'empresa_nome', (select e.razao_social from public.solicitacao s
               join public.empresa e on e.id = s.empresa_id
              where s.id = (x->>'solicitacao_id')::uuid)))
        from jsonb_array_elements(coalesce(v_base->'ofertas','[]'::jsonb)) x),
      '[]'::jsonb),
    'versao_rpc', 'v17');
end $$;

-- ===== 2) contrato novo: sem duplicar pendente da mesma empresa =====
create or replace function public.registrar_solicitacao_contrato_v10(
  p_contratante jsonb, p_empresa_id uuid default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  a jsonb; v_id uuid; v_repetida boolean := false;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria_criar_empresa_teste'; end if;
  if not public.eh_admin() and not exists (
      select 1 from public.empresa e where e.id=v_empresa
        and e.responsavel_perfil_id=public.perfil_passageiro_atual_id()) then
    raise exception 'sem_permissao_empresa'; end if;
  a := public.validar_parte_contrato_v7(p_contratante,'contratante');
  select id into v_id from public.solicitacao_contrato
   where empresa_id = v_empresa and situacao in ('solicitado','em_analise')
   order by criado_em desc limit 1 for update;
  if v_id is not null then
    v_repetida := true;
    update public.solicitacao_contrato set
      solicitado_por = v_pessoa, situacao = 'solicitado',
      contratante_nome = a->>'nome',
      contratante_nacionalidade = a->>'nacionalidade',
      contratante_estado_civil = a->>'estado_civil',
      contratante_cpf_cnpj = a->>'cpf_cnpj',
      contratante_rua = a->>'rua', contratante_numero = a->>'numero',
      contratante_bairro = a->>'bairro', contratante_cidade = a->>'cidade',
      contratante_uf = a->>'uf', contratante_cep = a->>'cep',
      contratante_representante = a->>'representante'
     where id = v_id;
  else
    insert into public.solicitacao_contrato (empresa_id,solicitado_por,
      contratante_nome,contratante_nacionalidade,contratante_estado_civil,
      contratante_cpf_cnpj,contratante_rua,contratante_numero,contratante_bairro,
      contratante_cidade,contratante_uf,contratante_cep,contratante_representante)
    values (v_empresa,v_pessoa,a->>'nome',a->>'nacionalidade',a->>'estado_civil',
      a->>'cpf_cnpj',a->>'rua',a->>'numero',a->>'bairro',a->>'cidade',a->>'uf',
      a->>'cep',a->>'representante')
    returning id into v_id;
  end if;
  return jsonb_build_object('solicitacao_contrato_id',v_id,'empresa_id',v_empresa,
    'situacao','solicitado','repetida',v_repetida,
    'aguardando_analise_admin', true);
end $$;

-- ===== 2/3) painel admin: solicitacoes + aceitar/recusar + limite =====
create or replace function public.admin_listar_empresas_v17()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_base jsonb;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  v_base := public.admin_listar_empresas_v13();
  return v_base || jsonb_build_object(
    'solicitacoes_contrato', coalesce((
      select jsonb_agg(jsonb_build_object(
          'solicitacao_contrato_id', sc.id,
          'empresa_id', sc.empresa_id,
          'empresa_razao_social', e.razao_social,
          'situacao', sc.situacao,
          'criado_em', sc.criado_em,
          'decidido_em', sc.decidido_em,
          'contratante', jsonb_build_object(
            'nome', sc.contratante_nome,
            'cpf_cnpj', sc.contratante_cpf_cnpj,
            'rua', sc.contratante_rua, 'numero', sc.contratante_numero,
            'bairro', sc.contratante_bairro, 'cidade', sc.contratante_cidade,
            'uf', sc.contratante_uf, 'cep', sc.contratante_cep,
            'representante', sc.contratante_representante))
        order by case when sc.situacao in ('solicitado','em_analise')
                      then 0 else 1 end, sc.criado_em desc)
        from public.solicitacao_contrato sc
        join public.empresa e on e.id = sc.empresa_id), '[]'::jsonb),
    'contratos_pendentes', (select count(*)::integer
      from public.solicitacao_contrato
      where situacao in ('solicitado','em_analise')),
    'versao_rpc', 'v17');
end $$;

create or replace function public.admin_resumo_v17()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return public.admin_resumo_v13() || jsonb_build_object(
    'contratos_pendentes', (select count(*)::integer
      from public.solicitacao_contrato
      where situacao in ('solicitado','em_analise')),
    'versao_rpc', 'v17');
end $$;

create or replace function public.admin_decidir_contrato_v17(
  p_solicitacao_contrato_id uuid, p_aceitar boolean,
  p_limite_centavos bigint default null, p_observacao text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_sc public.solicitacao_contrato%rowtype;
  v_con public.contrato_empresarial%rowtype;
  v_antes jsonb;
begin
  if not public.eh_admin() or v_admin is null then
    raise exception 'somente_admin'; end if;
  select * into v_sc from public.solicitacao_contrato
   where id = p_solicitacao_contrato_id for update;
  if not found then raise exception 'solicitacao_contrato_nao_encontrada'; end if;
  v_antes := jsonb_build_object('situacao', v_sc.situacao,
    'empresa_id', v_sc.empresa_id);

  if not coalesce(p_aceitar,false) then
    if v_sc.situacao = 'recusado' then
      return jsonb_build_object('situacao','recusado','repetida',true,
        'solicitacao_contrato_id', v_sc.id, 'empresa_id', v_sc.empresa_id);
    end if;
    if v_sc.situacao = 'aprovado' then
      raise exception 'contrato_ja_aprovado'; end if;
    update public.solicitacao_contrato
       set situacao = 'recusado', decidido_em = now(),
           analise_admin = nullif(trim(coalesce(p_observacao,'')),'')
     where id = v_sc.id;
    insert into public.auditoria(ator_tipo,ator_id,acao,entidade,entidade_id,
      resumo_antes,resumo_depois,origem)
    values ('admin',v_admin,'recusar_solicitacao_contrato',
      'solicitacao_contrato',v_sc.id,v_antes,
      jsonb_build_object('situacao','recusado'),'funcao_servidor_v17');
    return jsonb_build_object('situacao','recusado','repetida',false,
      'solicitacao_contrato_id', v_sc.id, 'empresa_id', v_sc.empresa_id);
  end if;

  if p_limite_centavos is null or p_limite_centavos < 0
     or p_limite_centavos > 100000000 then
    raise exception 'limite_credito_invalido'; end if;
  if v_sc.situacao = 'recusado' then
    raise exception 'solicitacao_recusada_empresa_precisa_solicitar_de_novo';
  end if;

  select * into v_con from public.contrato_empresarial
   where empresa_id = v_sc.empresa_id and situacao = 'ativo'
   order by criado_em desc limit 1 for update;
  if v_con.id is null then
    insert into public.contrato_empresarial(
      empresa_id, situacao, modalidades_autorizadas, condicoes_negociadas,
      limite_credito_centavos, dia_fechamento, prazo_pagamento_dias,
      vencimento_regra, vigencia_inicio, vigencia_fim)
    values (v_sc.empresa_id, 'ativo',
      array['economica','normal','urgente'],
      jsonb_build_object(
        'origem','solicitacao_contrato_v17',
        'solicitacao_contrato_id', v_sc.id,
        'fechamento_e_vencimento','a_definir_com_a_empresa',
        'observacao_admin', nullif(trim(coalesce(p_observacao,'')),'')),
      p_limite_centavos, 'a_definir', 0,
      'a_definir_com_a_empresa_sem_cobranca_automatica',
      (now() at time zone 'America/Sao_Paulo')::date, null)
    returning * into v_con;
    insert into public.contrato_evento(contrato_id,tipo,detalhe,autorizado_por)
    values (v_con.id,'criacao',
      jsonb_build_object('limite_credito_centavos',p_limite_centavos,
        'solicitacao_contrato_id',v_sc.id), v_admin);
  else
    update public.contrato_empresarial
       set limite_credito_centavos = p_limite_centavos,
           modalidades_autorizadas = array['economica','normal','urgente'],
           atualizado_em = now()
     where id = v_con.id returning * into v_con;
    insert into public.contrato_evento(contrato_id,tipo,detalhe,autorizado_por)
    values (v_con.id,'novo_limite',
      jsonb_build_object('limite_credito_centavos',p_limite_centavos,
        'solicitacao_contrato_id',v_sc.id), v_admin);
  end if;

  update public.solicitacao_contrato
     set situacao = 'aprovado', decidido_em = coalesce(decidido_em, now()),
         analise_admin = nullif(trim(coalesce(p_observacao,'')),'')
   where id = v_sc.id;
  insert into public.auditoria(ator_tipo,ator_id,acao,entidade,entidade_id,
    resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'aceitar_contrato_e_liberar_credito',
    'contrato_empresarial',v_con.id,v_antes,
    jsonb_build_object('situacao','ativo',
      'limite_credito_centavos',p_limite_centavos,
      'solicitacao_contrato_id',v_sc.id,'empresa_id',v_sc.empresa_id),
    'funcao_servidor_v17');
  return jsonb_build_object('situacao','aprovado','repetida',false,
    'solicitacao_contrato_id', v_sc.id, 'empresa_id', v_sc.empresa_id,
    'contrato_id', v_con.id, 'contrato_situacao','ativo',
    'limite_credito_centavos', v_con.limite_credito_centavos);
end $$;

create or replace function public.admin_definir_limite_contrato_v17(
  p_empresa_id uuid, p_limite_centavos bigint)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_con public.contrato_empresarial%rowtype; v_antes bigint;
begin
  if not public.eh_admin() or v_admin is null then
    raise exception 'somente_admin'; end if;
  if p_limite_centavos is null or p_limite_centavos < 0
     or p_limite_centavos > 100000000 then
    raise exception 'limite_credito_invalido'; end if;
  select * into v_con from public.contrato_empresarial
   where empresa_id = p_empresa_id and situacao = 'ativo'
   order by criado_em desc limit 1 for update;
  if v_con.id is null then raise exception 'sem_contrato_ativo'; end if;
  v_antes := v_con.limite_credito_centavos;
  update public.contrato_empresarial
     set limite_credito_centavos = p_limite_centavos, atualizado_em = now()
   where id = v_con.id returning * into v_con;
  insert into public.contrato_evento(contrato_id,tipo,detalhe,autorizado_por)
  values (v_con.id,'novo_limite',
    jsonb_build_object('limite_antes_centavos',v_antes,
      'limite_credito_centavos',p_limite_centavos), v_admin);
  insert into public.auditoria(ator_tipo,ator_id,acao,entidade,entidade_id,
    resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'definir_limite_contrato','contrato_empresarial',
    v_con.id,jsonb_build_object('limite_credito_centavos',v_antes),
    jsonb_build_object('limite_credito_centavos',p_limite_centavos),
    'funcao_servidor_v17');
  return jsonb_build_object('empresa_id',p_empresa_id,'contrato_id',v_con.id,
    'contrato_situacao','ativo',
    'limite_credito_centavos',v_con.limite_credito_centavos);
end $$;

-- ===== permissoes =====
revoke all on function public.salvar_minha_foto_perfil(text) from public, anon;
revoke all on function public.minha_foto_perfil() from public, anon;
revoke all on function public.minhas_solicitacoes_v17() from public, anon;
revoke all on function public.listar_ofertas_profissional_v17() from public, anon;
revoke all on function public.admin_listar_empresas_v17() from public, anon;
revoke all on function public.admin_resumo_v17() from public, anon;
revoke all on function public.admin_decidir_contrato_v17(uuid,boolean,bigint,text) from public, anon;
revoke all on function public.admin_definir_limite_contrato_v17(uuid,bigint) from public, anon;
grant execute on function public.salvar_minha_foto_perfil(text) to authenticated;
grant execute on function public.minha_foto_perfil() to authenticated;
grant execute on function public.minhas_solicitacoes_v17() to authenticated;
grant execute on function public.listar_ofertas_profissional_v17() to authenticated;
grant execute on function public.admin_listar_empresas_v17() to authenticated;
grant execute on function public.admin_resumo_v17() to authenticated;
grant execute on function public.admin_decidir_contrato_v17(uuid,boolean,bigint,text) to authenticated;
grant execute on function public.admin_definir_limite_contrato_v17(uuid,bigint) to authenticated;

commit;
