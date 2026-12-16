-- 128: ida e volta por veiculo (decisao de Carlos em 2026-12-16)
-- PF: moto R$ 1,80/km e carro R$ 2,60/km sobre ida+volta.
-- Empresarial: ida na tarifa da modalidade + volta a R$ 1,80/km (moto)
-- ou R$ 2,60/km (carro). Somente Supabase de teste; sem novo APK.
begin;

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
declare t jsonb; d jsonb; f jsonb; iv jsonb; dem jsonb; v_fid jsonb;
  v_km numeric; v_cent_km bigint; v_minimo bigint; v_base bigint;
  v_din numeric := 0; v_hora time; v_desc_pct numeric := 0; v_desc bigint;
  v_final bigint; v_versao integer; v_din_versao integer;
  v_pico numeric; v_chuva_pct numeric; v_teto numeric; v_chuva_ativa boolean;
  v_iv_cent_km bigint; v_raio integer; v_fresca integer; v_janela integer;
  v_limiar numeric; v_razao_max numeric; v_online integer; v_pendentes integer;
  v_demanda integer; v_razao numeric; v_falta numeric; v_faixa text := 'normal';
  v_pct_faixa numeric := 0; v_ponto geography; i integer;
  v_faixas jsonb; v_pcts jsonb;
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
    v_iv_cent_km := coalesce((iv->>(p_veiculo||'_centavos_km'))::bigint,
      (iv->>'centavos_km')::bigint,
      case when p_veiculo='carro' then 260 else 180 end);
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
  v_demanda := v_pendentes + 1;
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
    v_pct_faixa := case when v_razao >= v_limiar then v_pico else 0 end;
  elsif v_hora >= '05:00' and v_hora < '06:00' then
    v_faixa := 'demanda_05_06';
    v_pct_faixa := coalesce((dem->>'demanda_05_06_percentual')::numeric,0) * v_falta;
  elsif v_hora >= '09:00' and v_hora < '11:30' then
    v_faixa := 'demanda_09_1130';
    v_pct_faixa := coalesce((dem->>'demanda_09_1130_max_percentual')::numeric,10) * v_falta;
  elsif v_hora >= '11:30' and v_hora < '13:30' then
    v_faixa := 'demanda_1130_1330';
    v_pct_faixa := coalesce((dem->>'demanda_1130_1330_max_percentual')::numeric,15) * v_falta;
  elsif v_hora >= '13:30' and v_hora < '15:30' then
    v_faixa := 'demanda_1330_1530';
    v_pct_faixa := coalesce((dem->>'demanda_1330_1530_max_percentual')::numeric,10) * v_falta;
  elsif v_hora >= '20:00' and v_hora < '22:00' then
    v_faixa := 'demanda_20_22';
    v_pct_faixa := coalesce((dem->>'demanda_20_22_max_percentual')::numeric,
      (dem->>'demanda_20_22_percentual')::numeric,15) * v_falta;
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

  -- fidelidade generica por config: PF (0/5/7/10) ou empresarial (0/5/8, teto 8)
  v_fid := case when p_tipo = 'entrega_empresarial'
                then f->'empresarial' else f->'pf' end;
  if coalesce((v_fid->>'desconto_ativo')::boolean, false) then
    v_faixas := v_fid->'faixas_pedidos'; v_pcts := v_fid->'percentuais';
    if v_faixas is not null and v_pcts is not null then
      for i in 0 .. least(jsonb_array_length(v_faixas), jsonb_array_length(v_pcts)) - 1 loop
        if coalesce(p_pedidos_concluidos,0) >= (v_faixas->>i)::integer then
          v_desc_pct := (v_pcts->>i)::numeric;
        end if;
      end loop;
    end if;
    if p_tipo = 'entrega_empresarial' then
      v_desc_pct := least(v_desc_pct,
        coalesce((v_fid->>'teto_percentual')::numeric, 8), 8);
    end if;
  end if;
  v_desc := round(v_base * v_desc_pct / 100)::bigint;
  v_final := round((v_base - v_desc) * (1 + v_din/100))::bigint;
  return jsonb_build_object('preco_final_centavos', v_final,
    'preco_base_centavos', v_base,
    'dinamica_percentual', round(v_din,3), 'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'fidelidade_percentual', v_desc_pct,
    'regra_tarifaria_versao', v_versao, 'dinamica_versao', v_din_versao,
    'ida_volta', coalesce(p_ida_volta,false),
    'faixa_dinamica', v_faixa, 'profissionais_online_regiao', v_online,
    'pedidos_pendentes_regiao', v_pendentes, 'razao_demanda', round(v_razao,3));
end $$;

-- Nova versao da config ida_volta, preservando chaves existentes.
do $$
declare
  v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb;
  v_nova integer;
  v_id uuid;
  v_admin uuid;
begin
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:ida_volta'));
  select * into v_atual
    from public.configuracao_sistema
   where chave='ida_volta' and vigente_desde <= now()
   order by versao desc limit 1;
  if v_atual.id is null then
    raise exception 'config_ida_volta_ausente';
  end if;
  v_valor := coalesce(v_atual.valor,'{}'::jsonb) || jsonb_build_object(
    'moto_centavos_km', 180,
    'carro_centavos_km', 260,
    'centavos_km', 180,
    'sobre', 'ida_mais_volta',
    'aplica', jsonb_build_array('entrega_pf','entrega_empresarial'),
    'composicao_pf', 'tarifa_do_veiculo_sobre_ida_mais_volta',
    'composicao_empresarial', 'ida_na_modalidade_mais_volta_na_tarifa_do_veiculo',
    'observacao', 'Carlos definiu carro ida e volta a R$ 2,60/km em 2026-12-16; moto preservada a R$ 1,80/km.'
  );
  if v_valor = v_atual.valor then
    return;
  end if;
  select id into v_admin
    from public.admin_usuario
   where ativo
   order by criado_em
   limit 1;
  select coalesce(max(versao),0)+1 into v_nova
    from public.configuracao_sistema where chave='ida_volta';
  insert into public.configuracao_sistema
    (chave,versao,valor,vigente_desde,criado_por,motivo)
  values
    ('ida_volta',v_nova,v_valor,now(),v_admin,
     '128: carro ida e volta R$ 2,60/km; moto R$ 1,80/km (Carlos, 2026-12-16)')
  returning id into v_id;
  insert into public.auditoria
    (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values
    ('admin',v_admin,'atualizar_config_ida_volta_carro',
     'configuracao_sistema',v_id,
     jsonb_build_object('versao',v_atual.versao,'valor',v_atual.valor),
     jsonb_build_object('versao',v_nova,'valor',v_valor),
     'migracao_teste_128');
end $$;


-- Controle administrativo da tarifa ida e volta (sem novo APK).
create or replace function public.estado_ida_volta()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb; v_versao integer;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select valor, versao into v, v_versao
    from public.configuracao_sistema
   where chave='ida_volta' and vigente_desde <= now()
   order by versao desc limit 1;
  return jsonb_build_object('versao',v_versao,'config',coalesce(v,'{}'::jsonb));
end $$;

create or replace function public.atualizar_config_ida_volta(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare
  v_admin uuid;
  v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb;
  v_nova integer;
  v_id uuid;
  v_moto integer;
  v_carro integer;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida';
  end if;
  v_admin := public.admin_atual_id_v11();
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:ida_volta'));
  select * into v_atual
    from public.configuracao_sistema
   where chave='ida_volta' and vigente_desde <= now()
   order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_ida_volta_ausente'; end if;
  v_moto := coalesce((p_config->>'moto_centavos_km')::integer,
                     (v_atual.valor->>'moto_centavos_km')::integer, 180);
  v_carro := coalesce((p_config->>'carro_centavos_km')::integer,
                      (v_atual.valor->>'carro_centavos_km')::integer, 260);
  if v_moto not between 1 and 10000 or v_carro not between 1 and 10000 then
    raise exception 'ida_volta_fora_limites';
  end if;
  v_valor := coalesce(v_atual.valor,'{}'::jsonb) || jsonb_build_object(
    'moto_centavos_km', v_moto,
    'carro_centavos_km', v_carro,
    'centavos_km', v_moto,
    'sobre', 'ida_mais_volta',
    'aplica', jsonb_build_array('entrega_pf','entrega_empresarial'),
    'composicao_pf', 'tarifa_do_veiculo_sobre_ida_mais_volta',
    'composicao_empresarial', 'ida_na_modalidade_mais_volta_na_tarifa_do_veiculo'
  );
  if v_valor = v_atual.valor then
    return jsonb_build_object('versao',v_atual.versao,'repetida',true,'config',v_valor);
  end if;
  select coalesce(max(versao),0)+1 into v_nova
    from public.configuracao_sistema where chave='ida_volta';
  insert into public.configuracao_sistema
    (chave,versao,valor,vigente_desde,criado_por,motivo)
  values
    ('ida_volta',v_nova,v_valor,now(),v_admin,
     'Configuracao ida e volta pelo administrador (128)')
  returning id into v_id;
  insert into public.auditoria
    (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values
    ('admin',v_admin,'atualizar_config_ida_volta','configuracao_sistema',v_id,
     jsonb_build_object('versao',v_atual.versao,'valor',v_atual.valor),
     jsonb_build_object('versao',v_nova,'valor',v_valor),'funcao_servidor');
  return jsonb_build_object('versao',v_nova,'repetida',false,'config',v_valor);
end $$;

revoke all on function public.estado_ida_volta() from public, anon;
revoke all on function public.atualizar_config_ida_volta(jsonb) from public, anon;
grant execute on function public.estado_ida_volta() to authenticated;
grant execute on function public.atualizar_config_ida_volta(jsonb) to authenticated;

commit;
