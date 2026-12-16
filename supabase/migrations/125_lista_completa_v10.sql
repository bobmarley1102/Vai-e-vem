-- 125: lista completa autorizada por Carlos (somente teste, sem producao)
-- 1) Dinamica por demanda/disponibilidade na regiao da retirada.
-- 2) Indicacao/compartilhar (beneficio PENDENTE, nenhum valor inventado).
-- 3) Contrato: somente cadastro da empresa contratante.
-- 4) Estado/pedidos/carteira isolados da propria conta (sem demo).
-- Tarifas/modalidades/ida-e-volta da v8 preservadas.
begin;

-- ===== configuracao da dinamica por demanda (defaults transparentes) =====
-- Percentuais definidos por Carlos: pico 10, chuva 15, teto 25,
-- madrugada 15..25. Faixas "conforme demanda": percentual 0 ate Carlos
-- definir (admin pode configurar depois, com auditoria).
do $$
declare v_atual public.configuracao_sistema%rowtype; v_nova integer; v_admin uuid; v_valor jsonb;
begin
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  if not (v_atual.valor->'vigente' ? 'demanda') then
    select id into v_admin from public.admin_usuario
      where papel='administrador' and ativo order by criado_em limit 1;
    v_valor := jsonb_set(v_atual.valor, '{vigente,demanda}', jsonb_build_object(
      'ativa', true,
      'raio_m', 5000,
      'presenca_fresca_s', 180,
      'janela_pendentes_min', 15,
      'limiar_falta_razao', 0.5,
      'razao_falta_maxima', 2.0,
      'pico_manha_inicio','07:00','pico_manha_fim','09:00',
      'pico_tarde_inicio','17:00','pico_tarde_fim','20:00',
      'madrugada_inicio','22:00','madrugada_fim','05:00',
      'madrugada_minimo_percentual',15,'madrugada_maximo_percentual',25,
      'demanda_05_06_percentual',0,
      'demanda_09_1530_percentual',0,
      'demanda_20_22_percentual',0,
      'observacao','Demanda = pedidos pendentes na regiao + este pedido. Falta = demanda/profissionais aprovados online livres na regiao. Percentuais das faixas de demanda aguardam definicao de Carlos (0 por padrao).'));
    v_valor := jsonb_set(v_valor, '{grade_nova,ativa}', 'true'::jsonb);
    if v_admin is not null then
      select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='dinamica';
      insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
      values ('dinamica',v_nova,v_valor,now(),v_admin,
        '125: dinamica por demanda/disponibilidade autorizada por Carlos');
    end if;
  end if;
end $$;

insert into public.configuracao_sistema (chave,versao,valor,motivo) values
('indicacao',1,'{"beneficio_definido":false,"beneficio_indicador":null,"beneficio_indicado":null,"link_download":null,"observacao":"Beneficio e link oficial aguardam definicao de Carlos; nenhum valor inventado."}'::jsonb,
 '125: indicacao/compartilhar, beneficio pendente')
on conflict (chave,versao) do nothing;

-- ===== nucleo de preco v10 =====
-- p_online_override/p_pendentes_override: SOMENTE testes internos
-- (funcao sem grant ao app). No uso real conta presenca/pedidos.
create or replace function public.calcular_preco_v10_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz, p_ida_volta boolean default false,
  p_chuva_override boolean default null,
  p_urgente_negociado boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null,
  p_online_override integer default null,
  p_pendentes_override integer default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare t jsonb; d jsonb; f jsonb; iv jsonb; dem jsonb;
  v_km numeric; v_cent_km bigint; v_minimo bigint; v_base bigint;
  v_din numeric := 0; v_hora time; v_desc_pct numeric := 0; v_desc bigint;
  v_final bigint; v_versao integer; v_din_versao integer;
  v_pico numeric; v_chuva_pct numeric; v_teto numeric; v_chuva_ativa boolean;
  v_iv_cent_km bigint; v_raio integer; v_fresca integer; v_janela integer;
  v_limiar numeric; v_razao_max numeric; v_online integer; v_pendentes integer;
  v_demanda integer; v_razao numeric; v_falta numeric; v_faixa text := 'normal';
  v_pct_faixa numeric := 0; v_ponto geography;
begin
  if p_quando is null then raise exception 'instante_obrigatorio'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if coalesce(p_ida_volta,false) and p_tipo not in ('entrega_pf','entrega_empresarial') then
    raise exception 'ida_volta_somente_entrega'; end if;
  if (p_retirada_lat is null) <> (p_retirada_lng is null)
     or p_retirada_lat not between -90 and 90
     or p_retirada_lng not between -180 and 180 then
    raise exception 'coordenada_retirada_invalida'; end if;
  select valor, versao into t, v_versao from public.configuracao_sistema
    where chave='tarifas' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor, versao into d, v_din_versao from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor into f from public.configuracao_sistema
    where chave='fidelidade' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor into iv from public.configuracao_sistema
    where chave='ida_volta' and vigente_desde <= p_quando order by versao desc limit 1;
  if t is null or d is null or p_distancia_m is null or p_distancia_m < 0 then
    raise exception 'config_ou_distancia_invalida'; end if;
  v_km := p_distancia_m / 1000.0;
  if p_tipo = 'corrida' then
    v_cent_km := (t->>('corrida_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := coalesce((t->>('corrida_'||p_veiculo||'_minimo_centavos'))::bigint, 0);
  elsif p_tipo = 'entrega_pf' then
    v_cent_km := (t->>('entrega_pf_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->>('entrega_pf_'||p_veiculo||'_minimo_centavos'))::bigint;
  elsif p_tipo = 'entrega_empresarial' then
    if p_modalidade not in ('economica','normal','urgente') then
      raise exception 'modalidade_invalida'; end if;
    v_cent_km := (t->'empresarial'->p_modalidade->>(p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->'empresarial'->>'minimo_centavos')::bigint;
  else raise exception 'tipo_invalido'; end if;
  if v_cent_km is null then raise exception 'tarifa_nao_encontrada'; end if;
  if coalesce(p_ida_volta,false) then
    v_iv_cent_km := coalesce((iv->>'centavos_km')::bigint, 180);
    if p_tipo = 'entrega_empresarial' then
      v_base := greatest(round(v_km * v_cent_km + v_km * v_iv_cent_km)::bigint, v_minimo);
    else
      v_base := greatest(round(2 * v_km * v_iv_cent_km)::bigint, v_minimo);
    end if;
  else
    v_base := greatest(round(v_km * v_cent_km)::bigint, v_minimo);
  end if;

  dem := coalesce(d->'vigente'->'demanda','{}'::jsonb);
  v_pico := coalesce((d->'vigente'->>'pico_percentual')::numeric, 0);
  v_chuva_pct := coalesce((d->'vigente'->>'chuva_manual_percentual')::numeric, 0);
  v_teto := least(coalesce((d->'vigente'->>'teto_percentual')::numeric, 0), 25);
  v_chuva_ativa := coalesce(p_chuva_override,
    (d->'vigente'->>'chuva_manual_ativa')::boolean, false);
  v_raio := coalesce((dem->>'raio_m')::integer, 5000);
  v_fresca := coalesce((dem->>'presenca_fresca_s')::integer, 180);
  v_janela := coalesce((dem->>'janela_pendentes_min')::integer, 15);
  v_limiar := coalesce((dem->>'limiar_falta_razao')::numeric, 0.5);
  v_razao_max := greatest(coalesce((dem->>'razao_falta_maxima')::numeric, 2.0), v_limiar + 0.1);
  if p_retirada_lat is not null then
    v_ponto := st_setsrid(st_makepoint(p_retirada_lng,p_retirada_lat),4326)::geography;
  end if;
  if p_online_override is not null then v_online := greatest(p_online_override,0);
  else
    select count(*)::integer into v_online
    from public.presenca_profissional pr
    join public.perfil_profissional pp on pp.id = pr.profissional_id
    where pp.situacao_aprovacao='aprovado' and pr.online and not pr.em_servico
      and pr.atualizado_em >= p_quando - make_interval(secs => v_fresca)
      and (v_ponto is null or (pr.posicao is not null
           and st_dwithin(pr.posicao, v_ponto, v_raio)));
  end if;
  if p_pendentes_override is not null then v_pendentes := greatest(p_pendentes_override,0);
  else
    select count(*)::integer into v_pendentes
    from public.solicitacao s
    where s.situacao in ('criada','ofertada')
      and s.criada_em >= p_quando - make_interval(mins => v_janela)
      and (v_ponto is null or st_dwithin(s.origem_posicao, v_ponto, v_raio));
  end if;
  v_demanda := v_pendentes + 1; -- inclui este pedido
  v_razao := case when v_online = 0 then v_razao_max
                  else v_demanda::numeric / v_online end;
  v_falta := least(1, greatest(0, (v_razao - v_limiar) / (v_razao_max - v_limiar)));
  v_hora := (p_quando at time zone 'America/Sao_Paulo')::time;
  if v_hora >= coalesce((dem->>'madrugada_inicio')::time,'22:00'::time)
     or v_hora < coalesce((dem->>'madrugada_fim')::time,'05:00'::time) then
    v_faixa := 'madrugada';
    v_pct_faixa := coalesce((dem->>'madrugada_minimo_percentual')::numeric,15)
      + (coalesce((dem->>'madrugada_maximo_percentual')::numeric,25)
         - coalesce((dem->>'madrugada_minimo_percentual')::numeric,15)) * v_falta;
  elsif (v_hora >= coalesce((dem->>'pico_manha_inicio')::time,'07:00'::time)
         and v_hora < coalesce((dem->>'pico_manha_fim')::time,'09:00'::time))
     or (v_hora >= coalesce((dem->>'pico_tarde_inicio')::time,'17:00'::time)
         and v_hora < coalesce((dem->>'pico_tarde_fim')::time,'20:00'::time)) then
    v_faixa := 'pico';
    -- Pico so sobe com falta real na regiao (regra de Carlos).
    v_pct_faixa := case when v_razao >= v_limiar then v_pico else 0 end;
  elsif v_hora >= '05:00' and v_hora < '06:00' then
    v_faixa := 'demanda_05_06';
    v_pct_faixa := case when v_razao >= v_limiar
      then coalesce((dem->>'demanda_05_06_percentual')::numeric,0) else 0 end;
  elsif v_hora >= '09:00' and v_hora < '15:30' then
    v_faixa := 'demanda_09_1530';
    v_pct_faixa := case when v_razao >= v_limiar
      then coalesce((dem->>'demanda_09_1530_percentual')::numeric,0) else 0 end;
  elsif v_hora >= '20:00' and v_hora < '22:00' then
    v_faixa := 'demanda_20_22';
    v_pct_faixa := case when v_razao >= v_limiar
      then coalesce((dem->>'demanda_20_22_percentual')::numeric,0) else 0 end;
  else
    v_faixa := 'programada_sem_acrescimo'; -- 06-07 e 15:30-17
    v_pct_faixa := 0;
  end if;
  v_din := v_pct_faixa;
  if v_chuva_ativa then v_din := v_din + v_chuva_pct; end if;
  v_din := least(v_din, v_teto);
  if coalesce(p_urgente_negociado,false)
     and p_tipo='entrega_empresarial' and p_modalidade='urgente' then
    v_din := 0; end if;
  if p_tipo <> 'entrega_empresarial' and (f->'pf'->>'desconto_ativo')::boolean then
    v_desc_pct := case when coalesce(p_pedidos_concluidos,0) >= 20 then 10
                       when coalesce(p_pedidos_concluidos,0) >= 10 then 7
                       when coalesce(p_pedidos_concluidos,0) >= 5 then 5 else 0 end;
  end if;
  v_desc := round(v_base * v_desc_pct / 100)::bigint;
  v_final := round((v_base - v_desc) * (1 + v_din/100))::bigint;
  return jsonb_build_object('preco_final_centavos', v_final,
    'dinamica_percentual', round(v_din,3), 'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'regra_tarifaria_versao', v_versao, 'dinamica_versao', v_din_versao,
    'ida_volta', coalesce(p_ida_volta,false),
    'faixa_dinamica', v_faixa, 'profissionais_online_regiao', v_online,
    'pedidos_pendentes_regiao', v_pendentes, 'razao_demanda', round(v_razao,3));
end $$;

-- compatibilidade: caminhos antigos usam a mesma dinamica (sem coords =
-- regiao geral). Confirmacao v10 passa as coordenadas da retirada.
create or replace function public.calcular_preco_v7_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz, p_ida_volta boolean default false,
  p_chuva_override boolean default null,
  p_urgente_negociado boolean default false)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select public.calcular_preco_v10_em(p_tipo,p_veiculo,p_modalidade,
    p_distancia_m,p_pedidos_concluidos,p_quando,p_ida_volta,
    p_chuva_override,p_urgente_negociado,null,null,null,null)
$$;
create or replace function public.calcular_preco_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz, p_chuva_override boolean default null,
  p_urgente_negociado boolean default false)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select public.calcular_preco_v10_em(p_tipo,p_veiculo,p_modalidade,
    p_distancia_m,p_pedidos_concluidos,p_quando,false,
    p_chuva_override,p_urgente_negociado,null,null,null,null)
$$;

-- previa v10: cliente ve SO o preco final (+versoes)
create or replace function public.prever_preco_v10(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id();
  v_concluidos integer := 0; v_preco jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_perfil is null and public.empresa_atual_id() is null and not public.eh_admin() then
    raise exception 'perfil_passageiro_necessario'; end if;
  if v_perfil is not null then
    select pedidos_concluidos into v_concluidos from public.perfil_passageiro where id=v_perfil;
  end if;
  v_preco := public.calcular_preco_v10_em(p_tipo,p_veiculo,p_modalidade,
    p_distancia_m,v_concluidos,now(),coalesce(p_ida_volta,false),null,false,
    p_retirada_lat,p_retirada_lng,null,null);
  return jsonb_build_object(
    'preco_final_centavos',(v_preco->>'preco_final_centavos')::bigint,
    'regra_tarifaria_versao',(v_preco->>'regra_tarifaria_versao')::integer,
    'dinamica_versao',(v_preco->>'dinamica_versao')::integer,
    'ida_volta',coalesce(p_ida_volta,false));
end $$;

-- estado/config da dinamica: somente admin, versionado + auditoria
create or replace function public.estado_dinamica()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_atual public.configuracao_sistema%rowtype;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select * into v_atual from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  return jsonb_build_object(
    'chuva_manual_ativa',coalesce((v_atual.valor->'vigente'->>'chuva_manual_ativa')::boolean,false),
    'dinamica_versao',v_atual.versao,
    'pico_percentual',(v_atual.valor->'vigente'->>'pico_percentual')::numeric,
    'chuva_manual_percentual',(v_atual.valor->'vigente'->>'chuva_manual_percentual')::numeric,
    'teto_percentual',(v_atual.valor->'vigente'->>'teto_percentual')::numeric,
    'demanda',coalesce(v_atual.valor->'vigente'->'demanda','{}'::jsonb),
    'vigente_desde',v_atual.vigente_desde);
end $$;

create or replace function public.atualizar_config_dinamica(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb; v_dem jsonb; v_nova integer; v_id uuid; k text; v_num numeric;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida'; end if;
  select id into v_admin from public.admin_usuario
    where auth_user_id=auth.uid() and papel='administrador' and ativo;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  v_valor := v_atual.valor;
  foreach k in array array['pico_percentual','chuva_manual_percentual','teto_percentual'] loop
    if p_config ? k then
      v_num := (p_config->>k)::numeric;
      if v_num is null or v_num < 0 or v_num > 25 then
        raise exception 'percentual_fora_limite_%', k; end if;
      v_valor := jsonb_set(v_valor, array['vigente',k], to_jsonb(v_num));
    end if;
  end loop;
  if p_config ? 'chuva_manual_ativa' then
    v_valor := jsonb_set(v_valor,'{vigente,chuva_manual_ativa}',
      to_jsonb(coalesce((p_config->>'chuva_manual_ativa')::boolean,false)));
  end if;
  v_dem := coalesce(v_valor->'vigente'->'demanda','{}'::jsonb);
  if p_config ? 'demanda' then
    if jsonb_typeof(p_config->'demanda') <> 'object' then raise exception 'demanda_invalida'; end if;
    v_dem := v_dem || (p_config->'demanda');
    -- validacoes dos limites aprovados
    if coalesce((v_dem->>'raio_m')::integer,5000) not between 500 and 50000
       or coalesce((v_dem->>'presenca_fresca_s')::integer,180) not between 30 and 3600
       or coalesce((v_dem->>'janela_pendentes_min')::integer,15) not between 1 and 120
       or coalesce((v_dem->>'limiar_falta_razao')::numeric,0.5) not between 0 and 10
       or coalesce((v_dem->>'razao_falta_maxima')::numeric,2) not between 0.1 and 20
       or coalesce((v_dem->>'madrugada_minimo_percentual')::numeric,15) not between 0 and 25
       or coalesce((v_dem->>'madrugada_maximo_percentual')::numeric,25) not between 0 and 25
       or coalesce((v_dem->>'madrugada_minimo_percentual')::numeric,15)
          > coalesce((v_dem->>'madrugada_maximo_percentual')::numeric,25)
       or coalesce((v_dem->>'demanda_05_06_percentual')::numeric,0) not between 0 and 25
       or coalesce((v_dem->>'demanda_09_1530_percentual')::numeric,0) not between 0 and 25
       or coalesce((v_dem->>'demanda_20_22_percentual')::numeric,0) not between 0 and 25 then
      raise exception 'demanda_fora_limites'; end if;
    foreach k in array array['pico_manha_inicio','pico_manha_fim','pico_tarde_inicio',
      'pico_tarde_fim','madrugada_inicio','madrugada_fim'] loop
      if v_dem ? k and (v_dem->>k) !~ '^[0-9]{2}:[0-9]{2}$' then
        raise exception 'horario_invalido_%', k; end if;
    end loop;
    v_valor := jsonb_set(v_valor,'{vigente,demanda}',v_dem);
  end if;
  if v_valor = v_atual.valor then
    return jsonb_build_object('dinamica_versao',v_atual.versao,'repetida',true);
  end if;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='dinamica';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('dinamica',v_nova,v_valor,now(),v_admin,'Configuracao da dinamica pelo administrador (125)')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_dinamica','configuracao_sistema',v_id,
    jsonb_build_object('dinamica_versao',v_atual.versao,'valor',v_atual.valor->'vigente'),
    jsonb_build_object('dinamica_versao',v_nova,'valor',v_valor->'vigente'),'funcao_servidor');
  return jsonb_build_object('dinamica_versao',v_nova,'repetida',false);
end $$;
create or replace function public.criar_solicitacao_v10(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_passageiros_qtd integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_passageiro_lat double precision default null,
  p_passageiro_lng double precision default null,
  p_passageiro_precisao_m integer default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_perfil uuid := public.perfil_passageiro_atual_id();
  v_preco jsonb; v_id uuid; v_exist uuid; v_concluidos integer; v_qtd integer;
  v_dest_texto text := p_destino_texto;
  v_dest_lat double precision := p_destino_lat;
  v_dest_lng double precision := p_destino_lng;
begin
  if v_pessoa is null or v_perfil is null then
    raise exception 'perfil_passageiro_necessario'; end if;
  if p_tipo = 'entrega_empresarial' then
    raise exception 'usar_criar_solicitacao_empresa_v7'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if p_tipo='corrida' and p_veiculo='moto' and coalesce(p_passageiros_qtd,1) > 1 then
    raise exception 'moto_um_passageiro'; end if;
  if p_objeto_peso_g is not null and p_objeto_peso_g > 20000 then
    raise exception 'peso_acima_limite'; end if;
  if p_origem_lat not between -90 and 90 or p_destino_lat not between -90 and 90
     or p_origem_lng not between -180 and 180 or p_destino_lng not between -180 and 180
     or (p_passageiro_lat is null) <> (p_passageiro_lng is null)
     or p_passageiro_lat not between -90 and 90
     or p_passageiro_lng not between -180 and 180
     or (p_passageiro_precisao_m is not null
         and p_passageiro_precisao_m not between 0 and 10000) then
    raise exception 'coordenada_invalida'; end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id,
        'preco_final_centavos', preco_final_centavos, 'situacao', situacao,
        'ida_volta', ida_volta, 'paradas', public.paradas_json_v7(id),
        'repetida', true) from public.solicitacao where id = v_exist);
    end if;
  end if;
  -- destino principal = ultima parada, quando houver paradas
  if p_paradas is not null and jsonb_typeof(p_paradas)='array'
     and jsonb_array_length(p_paradas) > 0 then
    v_dest_texto := trim(p_paradas->-1->>'endereco_texto');
    v_dest_lat := (p_paradas->-1->>'lat')::double precision;
    v_dest_lng := (p_paradas->-1->>'lng')::double precision;
  end if;
  select pedidos_concluidos into v_concluidos
    from public.perfil_passageiro where id = v_perfil;
  v_preco := public.calcular_preco_v10_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_rota_m, v_concluidos, now(), coalesce(p_ida_volta,false), null, false,
    p_origem_lat, p_origem_lng, null, null);
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    solicitante_passageiro_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, objeto_descricao, objeto_peso_g,
    passageiros_qtd, chave_idempotencia, ida_volta,
    passageiro_lat, passageiro_lng, passageiro_precisao_m, passageiro_posicao_em)
  values (p_tipo, p_veiculo, null, v_perfil, v_pessoa,
    p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'regra_tarifaria_versao')::integer,
    (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    'individual', p_objeto_descricao, p_objeto_peso_g, p_passageiros_qtd,
    p_chave_idempotencia, coalesce(p_ida_volta,false),
    p_passageiro_lat, p_passageiro_lng, p_passageiro_precisao_m,
    case when p_passageiro_lat is null then null else now() end)
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'versao_rpc', 'v10'));
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'situacao', 'criada', 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id));
end $$;

-- reordenar paradas: so profissional designado, apos aceite, preco intacto
create or replace function public.criar_solicitacao_empresa_v10(
  p_modalidade text, p_veiculo text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_empresa_id uuid default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  v_preco jsonb; v_id uuid; v_exist uuid; v_qtd integer;
  v_contrato public.contrato_empresarial%rowtype;
  v_forma text := 'individual'; v_aviso text; v_comprometido bigint;
  v_dest_texto text := p_destino_texto;
  v_dest_lat double precision := p_destino_lat;
  v_dest_lng double precision := p_destino_lng;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria_criar_empresa_teste'; end if;
  if not public.eh_admin() and not exists (
      select 1 from public.empresa e where e.id = v_empresa
        and e.responsavel_perfil_id = public.perfil_passageiro_atual_id()
        and e.situacao = 'ativa') then
    raise exception 'sem_permissao_empresa'; end if;
  if p_modalidade not in ('economica','normal','urgente') then
    raise exception 'modalidade_invalida'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if p_objeto_peso_g is not null and p_objeto_peso_g > 20000 then
    raise exception 'peso_acima_limite'; end if;
  if p_origem_lat not between -90 and 90 or p_destino_lat not between -90 and 90
     or p_origem_lng not between -180 and 180 or p_destino_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id,
        'preco_final_centavos', preco_final_centavos, 'situacao', situacao,
        'forma_pagamento', forma_pagamento,
        'faturamento_contrato', forma_pagamento = 'contrato',
        'ida_volta', ida_volta, 'paradas', public.paradas_json_v7(id),
        'repetida', true) from public.solicitacao where id = v_exist);
    end if;
  end if;
  if p_paradas is not null and jsonb_typeof(p_paradas)='array'
     and jsonb_array_length(p_paradas) > 0 then
    v_dest_texto := trim(p_paradas->-1->>'endereco_texto');
    v_dest_lat := (p_paradas->-1->>'lat')::double precision;
    v_dest_lng := (p_paradas->-1->>'lng')::double precision;
  end if;
  v_preco := public.calcular_preco_v10_em('entrega_empresarial', p_veiculo,
    p_modalidade, p_distancia_rota_m, 0, now(),
    coalesce(p_ida_volta,false), null, false, p_origem_lat, p_origem_lng, null, null);
  select * into v_contrato from public.contrato_empresarial
   where empresa_id = v_empresa and situacao = 'ativo'
     and vigencia_inicio <= current_date
     and (vigencia_fim is null or vigencia_fim >= current_date)
   order by criado_em desc limit 1;
  if v_contrato.id is null then
    v_aviso := 'sem_contrato_ativo_pagamento_individual';
  elsif not (p_modalidade = any (v_contrato.modalidades_autorizadas)) then
    v_aviso := 'modalidade_nao_autorizada_no_contrato_pagamento_individual';
  else
    select coalesce(sum(preco_final_centavos),0) into v_comprometido
      from public.solicitacao
     where contrato_id = v_contrato.id and forma_pagamento = 'contrato'
       and situacao not in ('cancelada_solicitante','cancelada_profissional',
                            'expirada_sem_aceite');
    if v_comprometido + (v_preco->>'preco_final_centavos')::bigint
         > v_contrato.limite_credito_centavos then
      v_aviso := 'limite_credito_insuficiente_para_esta_entrega_pagamento_individual';
    else
      v_forma := 'contrato';
    end if;
  end if;
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    empresa_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, contrato_id,
    objeto_descricao, objeto_peso_g, chave_idempotencia, ida_volta)
  values ('entrega_empresarial', p_veiculo, p_modalidade,
    v_empresa, v_pessoa, p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'regra_tarifaria_versao')::integer, 0,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    v_forma, case when v_forma='contrato' then v_contrato.id end,
    p_objeto_descricao, p_objeto_peso_g, p_chave_idempotencia,
    coalesce(p_ida_volta,false))
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('empresa_id', v_empresa, 'forma_pagamento', v_forma,
      'aviso', v_aviso, 'ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'versao_rpc', 'v10'));
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'situacao', 'criada', 'empresa_id', v_empresa,
    'forma_pagamento', v_forma,
    'faturamento_contrato', v_forma = 'contrato',
    'aviso', v_aviso, 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id));
end $$;

-- ===== indicacao / compartilhar =====
create table if not exists public.codigo_indicacao (
  pessoa_id uuid primary key references public.pessoa(id) on delete restrict,
  codigo text not null unique check (codigo ~ '^[A-Z0-9]{6,12}$'),
  criado_em timestamptz not null default now()
);
create table if not exists public.indicacao (
  id uuid primary key default gen_random_uuid(),
  indicador_pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  indicado_pessoa_id uuid not null unique references public.pessoa(id) on delete restrict,
  codigo text not null,
  situacao text not null default 'registrada_beneficio_a_definir'
    check (situacao in ('registrada_beneficio_a_definir','beneficio_liberado','cancelada')),
  beneficio_indicador jsonb,
  beneficio_indicado jsonb,
  criado_em timestamptz not null default now(),
  check (indicador_pessoa_id <> indicado_pessoa_id)
);
create index if not exists indicacao_indicador_idx on public.indicacao(indicador_pessoa_id,criado_em desc);
alter table public.codigo_indicacao enable row level security;
alter table public.codigo_indicacao force row level security;
alter table public.indicacao enable row level security;
alter table public.indicacao force row level security;
revoke all on public.codigo_indicacao from public, anon, authenticated;
revoke all on public.indicacao from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname='codigo_indicacao_escrita_servidor') then
    create trigger codigo_indicacao_escrita_servidor before insert or update or delete
      on public.codigo_indicacao for each row execute function public.bloquear_escrita_critica_app();
  end if;
  if not exists (select 1 from pg_trigger where tgname='indicacao_escrita_servidor') then
    create trigger indicacao_escrita_servidor before insert or update or delete
      on public.indicacao for each row execute function public.bloquear_escrita_critica_app();
  end if;
end $$;

create or replace function public.minha_indicacao()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_codigo text; v_cfg jsonb; v_qtd integer;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'perfil_necessario'; end if;
  select codigo into v_codigo from public.codigo_indicacao where pessoa_id=v_pessoa;
  if v_codigo is null then
    loop
      v_codigo := upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
      begin
        insert into public.codigo_indicacao(pessoa_id,codigo) values (v_pessoa,v_codigo);
        exit;
      exception when unique_violation then
        select codigo into v_codigo from public.codigo_indicacao where pessoa_id=v_pessoa;
        if v_codigo is not null then exit; end if;
      end;
    end loop;
  end if;
  select valor into v_cfg from public.configuracao_sistema
    where chave='indicacao' and vigente_desde <= now() order by versao desc limit 1;
  select count(*)::integer into v_qtd from public.indicacao where indicador_pessoa_id=v_pessoa;
  return jsonb_build_object('codigo',v_codigo,
    'link_download',v_cfg->>'link_download',
    'texto_compartilhar','Conheca o VAI E VEM: corridas e entregas do seu jeito. '
      || case when nullif(v_cfg->>'link_download','') is not null
              then 'Baixe aqui: '||(v_cfg->>'link_download')||' '
              else 'Peca o link de download para quem te indicou. ' end
      || 'Use meu codigo de indicacao: '||v_codigo,
    'indicados_qtd',v_qtd,
    'beneficio_definido',coalesce((v_cfg->>'beneficio_definido')::boolean,false),
    'beneficio_observacao','Beneficio para quem indica e quem entra ainda sera definido por Carlos.');
end $$;

create or replace function public.registrar_indicacao(p_codigo text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_indicador uuid;
  v_codigo text := upper(trim(coalesce(p_codigo,''))); v_exist public.indicacao%rowtype; v_id uuid;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'perfil_necessario'; end if;
  if v_codigo = '' then return jsonb_build_object('registrada',false,'motivo','sem_codigo'); end if;
  select pessoa_id into v_indicador from public.codigo_indicacao where codigo=v_codigo;
  if v_indicador is null then raise exception 'codigo_indicacao_invalido'; end if;
  if v_indicador = v_pessoa then raise exception 'indicacao_propria_nao_permitida'; end if;
  select * into v_exist from public.indicacao where indicado_pessoa_id=v_pessoa;
  if found then
    return jsonb_build_object('registrada',true,'repetida',true,'situacao',v_exist.situacao);
  end if;
  insert into public.indicacao(indicador_pessoa_id,indicado_pessoa_id,codigo)
  values (v_indicador,v_pessoa,v_codigo) returning id into v_id;
  return jsonb_build_object('registrada',true,'repetida',false,
    'situacao','registrada_beneficio_a_definir');
end $$;

create or replace function public.admin_definir_link_download(p_link text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype; v_nova integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if nullif(trim(coalesce(p_link,'')),'') is not null
     and trim(p_link) !~ '^https://' then raise exception 'link_https_obrigatorio'; end if;
  select id into v_admin from public.admin_usuario
    where auth_user_id=auth.uid() and papel='administrador' and ativo;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:indicacao'));
  select * into v_atual from public.configuracao_sistema
    where chave='indicacao' and vigente_desde <= now() order by versao desc limit 1;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='indicacao';
  insert into public.configuracao_sistema(chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('indicacao',v_nova,
    jsonb_set(coalesce(v_atual.valor,'{}'::jsonb),'{link_download}',
      case when nullif(trim(coalesce(p_link,'')),'') is null then 'null'::jsonb
           else to_jsonb(trim(p_link)) end),
    now(),v_admin,'125: link de download configurado pelo administrador')
  returning id into v_id;
  insert into public.auditoria(ator_tipo,ator_id,acao,entidade,entidade_id,resumo_depois,origem)
  values ('admin',v_admin,'definir_link_download','configuracao_sistema',v_id,
    jsonb_build_object('link_definido',nullif(trim(coalesce(p_link,'')),'') is not null),'funcao_servidor');
  return jsonb_build_object('link_download',nullif(trim(coalesce(p_link,'')),''),'versao',v_nova);
end $$;

-- ===== contrato: somente empresa contratante =====
create or replace function public.registrar_solicitacao_contrato_v10(
  p_contratante jsonb, p_empresa_id uuid default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  a jsonb; v_id uuid;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria_criar_empresa_teste'; end if;
  if not public.eh_admin() and not exists (
      select 1 from public.empresa e where e.id=v_empresa
        and e.responsavel_perfil_id=public.perfil_passageiro_atual_id()) then
    raise exception 'sem_permissao_empresa'; end if;
  a := public.validar_parte_contrato_v7(p_contratante,'contratante');
  insert into public.solicitacao_contrato (empresa_id,solicitado_por,
    contratante_nome,contratante_nacionalidade,contratante_estado_civil,
    contratante_cpf_cnpj,contratante_rua,contratante_numero,contratante_bairro,
    contratante_cidade,contratante_uf,contratante_cep,contratante_representante)
  values (v_empresa,v_pessoa,a->>'nome',a->>'nacionalidade',a->>'estado_civil',
    a->>'cpf_cnpj',a->>'rua',a->>'numero',a->>'bairro',a->>'cidade',a->>'uf',
    a->>'cep',a->>'representante')
  returning id into v_id;
  return jsonb_build_object('solicitacao_contrato_id',v_id,'empresa_id',v_empresa,
    'situacao','solicitado');
end $$;

-- leitura do contrato nao expoe bloco do contratado
create or replace function public.contrato_solicitacao_json_v7(
  s public.solicitacao_contrato)
returns jsonb language sql immutable security definer
set search_path = public, pg_temp as $$
  select jsonb_build_object('solicitacao_contrato_id',s.id,
    'empresa_id',s.empresa_id,'situacao',s.situacao,'criado_em',s.criado_em,
    'contratante',jsonb_build_object('nome',s.contratante_nome,
      'nacionalidade',s.contratante_nacionalidade,
      'estado_civil',s.contratante_estado_civil,
      'cpf_cnpj',s.contratante_cpf_cnpj,'rua',s.contratante_rua,
      'numero',s.contratante_numero,'bairro',s.contratante_bairro,
      'cidade',s.contratante_cidade,'uf',s.contratante_uf,
      'cep',s.contratante_cep,'representante',s.contratante_representante))
$$;

-- ===== estado isolado da propria conta =====
create or replace function public.meu_estado_v10()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_pass uuid := public.perfil_passageiro_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id();
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  return jsonb_build_object(
    'pessoa_id',v_pessoa,
    'nome',(select nome from public.pessoa where id=v_pessoa),
    'email',(select email_login from public.perfil_passageiro where id=v_pass),
    'whatsapp',(select whatsapp_login from public.perfil_profissional where id=v_prof),
    'perfil_passageiro_id',v_pass,
    'perfil_profissional_id',v_prof,
    'categoria_profissional',(select categoria from public.perfil_profissional where id=v_prof),
    'situacao_profissional',(select situacao_aprovacao from public.perfil_profissional where id=v_prof),
    'online',coalesce((select online from public.perfil_profissional where id=v_prof),false),
    'pedidos_concluidos',coalesce((select pedidos_concluidos from public.perfil_passageiro where id=v_pass),0),
    'empresa_id',public.empresa_atual_id(),
    'empresa_nome',(select razao_social from public.empresa where id=public.empresa_atual_id()),
    'eh_admin',public.eh_admin());
end $$;

create or replace function public.minhas_solicitacoes()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pass uuid := public.perfil_passageiro_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id();
  v_empresa uuid := public.empresa_atual_id(); v jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'solicitacao_id',s.id,'tipo',s.tipo,'veiculo',s.veiculo,
      'modalidade_empresarial',s.modalidade_empresarial,
      'origem_texto',s.origem_texto,'destino_texto',s.destino_texto,
      'distancia_rota_m',s.distancia_rota_m,
      'preco_final_centavos',s.preco_final_centavos,
      'situacao',s.situacao,'forma_pagamento',s.forma_pagamento,
      'ida_volta',s.ida_volta,'criada_em',s.criada_em,
      'concluida_em',s.concluida_em,
      'sou_profissional',s.profissional_id is not null and s.profissional_id=v_prof)
      order by s.criada_em desc),'[]'::jsonb) into v
  from (select * from public.solicitacao
        where (v_pass is not null and solicitante_passageiro_id=v_pass)
           or (v_empresa is not null and empresa_id=v_empresa)
           or (v_prof is not null and profissional_id=v_prof)
        order by criada_em desc limit 50) s;
  return jsonb_build_object('solicitacoes',v);
end $$;

create or replace function public.minha_carteira_passageiro_resumo()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pass uuid := public.perfil_passageiro_atual_id(); v_cart public.carteira%rowtype; v_mov jsonb;
begin
  if auth.uid() is null or v_pass is null then raise exception 'perfil_passageiro_necessario'; end if;
  select * into v_cart from public.carteira where perfil_passageiro_id=v_pass;
  if not found then return jsonb_build_object('saldo_centavos',0,'movimentacoes','[]'::jsonb); end if;
  select coalesce(jsonb_agg(jsonb_build_object('tipo',tipo,'valor_centavos',valor_centavos,
      'descricao',descricao,'criado_em',criado_em) order by criado_em desc),'[]'::jsonb)
    into v_mov from (select * from public.movimentacao_financeira
      where carteira_id=v_cart.id order by criado_em desc limit 30) m;
  return jsonb_build_object('saldo_centavos',v_cart.saldo_centavos,'movimentacoes',v_mov);
end $$;

-- ===== permissoes =====
revoke all on function public.calcular_preco_v10_em(text,text,text,integer,integer,timestamptz,boolean,boolean,boolean,double precision,double precision,integer,integer) from public, anon, authenticated;
revoke all on function public.calcular_preco_v7_em(text,text,text,integer,integer,timestamptz,boolean,boolean,boolean) from public, anon, authenticated;
revoke all on function public.calcular_preco_em(text,text,text,integer,integer,timestamptz,boolean,boolean) from public, anon, authenticated;
revoke all on function public.contrato_solicitacao_json_v7(public.solicitacao_contrato) from public, anon, authenticated;
-- caminho antigo de contrato (com contratado) fechado para o app
revoke all on function public.registrar_solicitacao_contrato_v7(jsonb,jsonb,text,text,uuid) from public, anon, authenticated;

revoke all on function public.prever_preco_v10(text,text,text,integer,boolean,double precision,double precision) from public, anon;
revoke all on function public.atualizar_config_dinamica(jsonb) from public, anon;
revoke all on function public.estado_dinamica() from public, anon;
revoke all on function public.criar_solicitacao_v10(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer) from public, anon;
revoke all on function public.criar_solicitacao_empresa_v10(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid) from public, anon;
revoke all on function public.minha_indicacao() from public, anon;
revoke all on function public.registrar_indicacao(text) from public, anon;
revoke all on function public.admin_definir_link_download(text) from public, anon;
revoke all on function public.registrar_solicitacao_contrato_v10(jsonb,uuid) from public, anon;
revoke all on function public.meu_estado_v10() from public, anon;
revoke all on function public.minhas_solicitacoes() from public, anon;
revoke all on function public.minha_carteira_passageiro_resumo() from public, anon;

grant execute on function public.prever_preco_v10(text,text,text,integer,boolean,double precision,double precision) to authenticated;
grant execute on function public.atualizar_config_dinamica(jsonb) to authenticated;
grant execute on function public.estado_dinamica() to authenticated;
grant execute on function public.criar_solicitacao_v10(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer) to authenticated;
grant execute on function public.criar_solicitacao_empresa_v10(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid) to authenticated;
grant execute on function public.minha_indicacao() to authenticated;
grant execute on function public.registrar_indicacao(text) to authenticated;
grant execute on function public.admin_definir_link_download(text) to authenticated;
grant execute on function public.registrar_solicitacao_contrato_v10(jsonb,uuid) to authenticated;
grant execute on function public.meu_estado_v10() to authenticated;
grant execute on function public.minhas_solicitacoes() to authenticated;
grant execute on function public.minha_carteira_passageiro_resumo() to authenticated;

commit;
