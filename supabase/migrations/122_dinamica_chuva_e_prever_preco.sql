-- 122: dinamica completa no servidor (pico + chuva manual, teto 25%)
-- + prever_preco (previa do cliente = preco da confirmacao)
-- + definir_chuva_manual / estado_dinamica (somente administrador).
-- Causa do erro v5: a tela calculava km x tarifa local (so a base),
-- sem pico/chuva/fidelidade; o servidor ja aplicava o pico ao confirmar.
-- Agora previa e confirmacao usam a MESMA funcao de servidor.
-- Somente teste. Nenhum segredo neste arquivo.
begin;

-- Estado inicial explicito da chuva manual: desligada.
-- Nova versao da configuracao 'dinamica' copiando a vigente, so se a
-- chave ainda nao existir (idempotente ao reaplicar).
do $$
declare v_atual public.configuracao_sistema%rowtype; v_nova integer; v_admin uuid;
begin
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave = 'dinamica' and vigente_desde <= now()
    order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  -- A protecao de 095 exige administrador identificado em nova versao.
  -- Sem administrador ainda (ambiente novo), nao grava versao: o calculo
  -- trata a ausencia da chave como desligada ate o primeiro acionamento.
  select id into v_admin from public.admin_usuario
    where papel = 'administrador' and ativo order by criado_em limit 1;
  if v_admin is not null
     and not (v_atual.valor -> 'vigente' ? 'chuva_manual_ativa') then
    select coalesce(max(versao), 0) + 1 into v_nova
      from public.configuracao_sistema where chave = 'dinamica';
    insert into public.configuracao_sistema
      (chave, versao, valor, vigente_desde, criado_por, motivo)
    values ('dinamica', v_nova,
      jsonb_set(v_atual.valor, '{vigente,chuva_manual_ativa}', 'false'::jsonb),
      now(), v_admin, '122: estado da chuva manual (desligada por padrao)');
  end if;
end $$;

-- ---------- nucleo do calculo (interno, com instante simulavel) ----------
-- p_quando: instante do calculo (testes de pico/fora de pico sem mudar
-- o relogio real). p_chuva_override: somente testes internos; null =
-- vale o estado gravado na configuracao. p_urgente_negociado: excecao
-- do Urgente empresarial NEGOCIADO (sem dinamica). Hoje nao existe
-- caminho de preco negociado no calculo (criar_solicitacao nao negocia),
-- entao calcular_preco/prever_preco passam false e o Urgente de tabela
-- continua com dinamica, como antes -- nada quebra.
-- Esta funcao NAO e exposta ao app (sem grant para authenticated).
create or replace function public.calcular_preco_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz,
  p_chuva_override boolean default null,
  p_urgente_negociado boolean default false)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare t jsonb; d jsonb; f jsonb; v_km numeric; v_cent_km bigint; v_minimo bigint;
  v_base bigint; v_din numeric := 0; v_hora time; v_desc_pct numeric := 0;
  v_desc bigint; v_final bigint; v_versao integer; v_din_versao integer;
  v_pico numeric; v_chuva_pct numeric; v_teto numeric; v_chuva_ativa boolean;
begin
  if p_quando is null then raise exception 'instante_obrigatorio'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  select valor, versao into t, v_versao from public.configuracao_sistema
    where chave='tarifas' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor, versao into d, v_din_versao from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor into f from public.configuracao_sistema
    where chave='fidelidade' and vigente_desde <= p_quando order by versao desc limit 1;
  if t is null or d is null or p_distancia_m is null or p_distancia_m < 0 then
    raise exception 'config_ou_distancia_invalida';
  end if;
  v_km := p_distancia_m / 1000.0;
  if p_tipo = 'corrida' then
    v_cent_km := (t->>('corrida_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := coalesce((t->>('corrida_'||p_veiculo||'_minimo_centavos'))::bigint, 0);
  elsif p_tipo = 'entrega_pf' then
    v_cent_km := (t->>('entrega_pf_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->>('entrega_pf_'||p_veiculo||'_minimo_centavos'))::bigint;
  elsif p_tipo = 'entrega_empresarial' then
    if p_modalidade not in ('economica','normal','urgente') then raise exception 'modalidade_invalida'; end if;
    v_cent_km := (t->'empresarial'->p_modalidade->>(p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->'empresarial'->>'minimo_centavos')::bigint;
  else raise exception 'tipo_invalido'; end if;
  if v_cent_km is null then raise exception 'tarifa_nao_encontrada'; end if;
  v_base := greatest(round(v_km * v_cent_km)::bigint, v_minimo);

  -- Dinamica vigente: pico 07h-09h/17h-20h (America/Sao_Paulo) +
  -- chuva manual ligada pelo administrador, somados e limitados ao teto.
  v_pico := coalesce((d->'vigente'->>'pico_percentual')::numeric, 0);
  v_chuva_pct := coalesce((d->'vigente'->>'chuva_manual_percentual')::numeric, 0);
  v_teto := coalesce((d->'vigente'->>'teto_percentual')::numeric, 0);
  v_chuva_ativa := coalesce(p_chuva_override,
    (d->'vigente'->>'chuva_manual_ativa')::boolean, false);
  v_hora := (p_quando at time zone 'America/Sao_Paulo')::time;
  if (v_hora >= '07:00' and v_hora < '09:00')
     or (v_hora >= '17:00' and v_hora < '20:00') then
    v_din := v_din + v_pico;
  end if;
  if v_chuva_ativa then
    v_din := v_din + v_chuva_pct;
  end if;
  v_din := least(v_din, v_teto);
  -- Excecao: Urgente empresarial negociado nao recebe dinamica.
  if coalesce(p_urgente_negociado, false)
     and p_tipo = 'entrega_empresarial' and p_modalidade = 'urgente' then
    v_din := 0;
  end if;

  -- Fidelidade PF aplicada; empresarial somente contagem (desconto 0).
  if p_tipo <> 'entrega_empresarial' and (f->'pf'->>'desconto_ativo')::boolean then
    v_desc_pct := case when coalesce(p_pedidos_concluidos,0) >= 20 then 10
                       when coalesce(p_pedidos_concluidos,0) >= 10 then 7
                       when coalesce(p_pedidos_concluidos,0) >= 5 then 5 else 0 end;
  end if;
  v_desc := round(v_base * v_desc_pct / 100)::bigint;
  v_final := round((v_base - v_desc) * (1 + v_din/100))::bigint;
  return jsonb_build_object('preco_final_centavos', v_final,
    'dinamica_percentual', v_din,
    'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'regra_tarifaria_versao', v_versao,
    'dinamica_versao', v_din_versao);
end $$;

-- ---------- calcular_preco: mesma assinatura/retorno de 116 ----------
-- Usada por criar_solicitacao (confirmacao). Deixa de ser chamavel
-- direto pelo app: o cliente usa prever_preco, que so devolve o final.
create or replace function public.calcular_preco(p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  return public.calcular_preco_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_m, p_pedidos_concluidos, now(), null, false);
end $$;

-- ---------- previa do cliente: SO o preco final (+ versoes) ----------
-- Fidelidade vem da contagem do proprio perfil passageiro; o app nao
-- informa pedidos concluidos nem recebe abertura do calculo.
create or replace function public.prever_preco(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id();
  v_concluidos integer; v_preco jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_perfil is null then raise exception 'perfil_passageiro_necessario'; end if;
  select pedidos_concluidos into v_concluidos
    from public.perfil_passageiro where id = v_perfil;
  v_preco := public.calcular_preco(p_tipo, p_veiculo, p_modalidade,
    p_distancia_m, v_concluidos);
  return jsonb_build_object(
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'regra_tarifaria_versao', (v_preco->>'regra_tarifaria_versao')::integer,
    'dinamica_versao', (v_preco->>'dinamica_versao')::integer);
end $$;

-- ---------- chuva manual: somente administrador, versionada + auditoria ----------
create or replace function public.definir_chuva_manual(p_ativa boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype;
  v_antes boolean; v_nova_versao integer; v_nova_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_ativa is null then raise exception 'estado_obrigatorio'; end if;
  select id into v_admin from public.admin_usuario
    where auth_user_id = auth.uid() and papel = 'administrador' and ativo;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave = 'dinamica' and vigente_desde <= now()
    order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  v_antes := coalesce((v_atual.valor->'vigente'->>'chuva_manual_ativa')::boolean, false);
  if v_antes = p_ativa then
    return jsonb_build_object('chuva_manual_ativa', p_ativa,
      'dinamica_versao', v_atual.versao, 'repetida', true);
  end if;
  select coalesce(max(versao), 0) + 1 into v_nova_versao
    from public.configuracao_sistema where chave = 'dinamica';
  insert into public.configuracao_sistema
    (chave, versao, valor, vigente_desde, criado_por, motivo)
  values ('dinamica', v_nova_versao,
    jsonb_set(v_atual.valor, '{vigente,chuva_manual_ativa}', to_jsonb(p_ativa)),
    now(), v_admin,
    'Chuva manual ' || case when p_ativa then 'ligada' else 'desligada' end
      || ' pelo administrador')
  returning id into v_nova_id;
  insert into public.auditoria
    (ator_tipo, ator_id, acao, entidade, entidade_id, resumo_antes, resumo_depois, origem)
  values ('admin', v_admin, 'definir_chuva_manual', 'configuracao_sistema', v_nova_id,
    jsonb_build_object('chuva_manual_ativa', v_antes, 'dinamica_versao', v_atual.versao),
    jsonb_build_object('chuva_manual_ativa', p_ativa, 'dinamica_versao', v_nova_versao),
    'funcao_servidor');
  return jsonb_build_object('chuva_manual_ativa', p_ativa,
    'dinamica_versao', v_nova_versao, 'repetida', false);
end $$;

-- ---------- estado da dinamica para o painel do administrador ----------
create or replace function public.estado_dinamica()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_atual public.configuracao_sistema%rowtype;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select * into v_atual from public.configuracao_sistema
    where chave = 'dinamica' and vigente_desde <= now()
    order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  return jsonb_build_object(
    'chuva_manual_ativa',
      coalesce((v_atual.valor->'vigente'->>'chuva_manual_ativa')::boolean, false),
    'dinamica_versao', v_atual.versao,
    'pico_percentual', (v_atual.valor->'vigente'->>'pico_percentual')::numeric,
    'chuva_manual_percentual',
      (v_atual.valor->'vigente'->>'chuva_manual_percentual')::numeric,
    'teto_percentual', (v_atual.valor->'vigente'->>'teto_percentual')::numeric,
    'vigente_desde', v_atual.vigente_desde);
end $$;

revoke all on function public.calcular_preco_em(text,text,text,integer,integer,timestamptz,boolean,boolean)
  from public, anon, authenticated;
revoke all on function public.calcular_preco(text,text,text,integer,integer)
  from public, anon, authenticated;
revoke all on function public.prever_preco(text,text,text,integer) from public, anon;
revoke all on function public.definir_chuva_manual(boolean) from public, anon;
revoke all on function public.estado_dinamica() from public, anon;
grant execute on function public.prever_preco(text,text,text,integer) to authenticated;
grant execute on function public.definir_chuva_manual(boolean) to authenticated;
grant execute on function public.estado_dinamica() to authenticated;

commit;
