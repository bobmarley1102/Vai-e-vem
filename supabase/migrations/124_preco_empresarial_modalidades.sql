-- 124: corrige preco empresarial por modalidade (v8, somente teste).
-- Causa: com ida e volta ligada, calcular_preco_v7_em trocava a tarifa da
-- modalidade por 180 centavos/km x 2 para TODAS (Economica=Normal=Urgente).
-- Sem ida e volta ja diferia: 11379 m moto = 2162/3186/3983.
-- Correcao: empresarial ida e volta = ida na tarifa da modalidade/veiculo
-- (Econ 190/250, Normal 280/350, Urgente 350/420) + volta a 180/km,
-- minimo 800, dinamica pico/chuva teto 25% (Urgente negociado sem
-- dinamica), fidelidade empresarial nao aplicada. PF ida e volta
-- inalterada (180 x ida+volta). Cliente ve so preco final.
begin;

create or replace function public.calcular_preco_v7_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz, p_ida_volta boolean default false,
  p_chuva_override boolean default null,
  p_urgente_negociado boolean default false)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare t jsonb; d jsonb; f jsonb; iv jsonb; v_km numeric; v_cent_km bigint;
  v_minimo bigint; v_base bigint; v_din numeric := 0; v_hora time;
  v_desc_pct numeric := 0; v_desc bigint; v_final bigint; v_versao integer;
  v_din_versao integer; v_pico numeric; v_chuva_pct numeric; v_teto numeric;
  v_chuva_ativa boolean; v_iv_cent_km bigint;
begin
  if p_quando is null then raise exception 'instante_obrigatorio'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if coalesce(p_ida_volta,false) and p_tipo not in ('entrega_pf','entrega_empresarial') then
    raise exception 'ida_volta_somente_entrega'; end if;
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
      -- 124: ida na tarifa da modalidade/veiculo + volta a 180 centavos/km.
      -- Antes a volta substituia tudo por 180x2 e igualava as modalidades.
      v_base := greatest(round(v_km * v_cent_km + v_km * v_iv_cent_km)::bigint, v_minimo);
    else
      v_base := greatest(round(2 * v_km * v_iv_cent_km)::bigint, v_minimo);
    end if;
  else
    v_base := greatest(round(v_km * v_cent_km)::bigint, v_minimo);
  end if;
  v_pico := coalesce((d->'vigente'->>'pico_percentual')::numeric, 0);
  v_chuva_pct := coalesce((d->'vigente'->>'chuva_manual_percentual')::numeric, 0);
  v_teto := coalesce((d->'vigente'->>'teto_percentual')::numeric, 0);
  v_chuva_ativa := coalesce(p_chuva_override,
    (d->'vigente'->>'chuva_manual_ativa')::boolean, false);
  v_hora := (p_quando at time zone 'America/Sao_Paulo')::time;
  if (v_hora >= '07:00' and v_hora < '09:00')
     or (v_hora >= '17:00' and v_hora < '20:00') then
    v_din := v_din + v_pico; end if;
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
    'dinamica_percentual', v_din, 'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'regra_tarifaria_versao', v_versao, 'dinamica_versao', v_din_versao,
    'ida_volta', coalesce(p_ida_volta,false));
end $$;

revoke all on function public.calcular_preco_v7_em(text,text,text,integer,integer,timestamptz,boolean,boolean,boolean) from public, anon, authenticated;

commit;
