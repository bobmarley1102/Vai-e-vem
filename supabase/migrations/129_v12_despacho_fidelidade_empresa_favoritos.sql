-- 129: VAI E VEM v12 backend (SERVIDOR, somente Supabase de TESTE)
-- Autorizado por Carlos (lista v12). Sem producao, sem custo, sem dinheiro
-- real, sem credencial. Idempotente (replay seguro).
--
-- DIAGNOSTICO do pedido preso em "Procurando profissional" (2026-12-16,
-- leitura do banco de teste): havia 1 profissional aprovado, online nas
-- duas flags, preferencia 'ambos', moto ativa, a 178 m da retirada, e o
-- pedido era do proprio Carlos -- e a oferta FOI criada (self-order nao e
-- bloqueado). O que travou: (1) presenca/GPS com 397 s > limite de 180 s,
-- (2) oferta valida so 60 s e ja vencida ainda 'pendente', (3) re-despacho
-- disparado pelo profissional so olhava pedidos das ultimas 2 h, (4) so um
-- veiculo podia ficar 'ativo' (carro salvo inativo nunca recebia oferta),
-- (5) flags online duplicadas (perfil x presenca) podiam divergir e
-- em_servico podia ficar preso. Correcoes abaixo + diagnostico_despacho_v12.
--
-- 1) Despacho em niveis: A) posicao fresca (180 s) dentro do raio (5 km);
--    B) posicao ate presenca_maxima_s (1800 s) dentro do raio ampliado
--    (15 km); C) online aprovado compativel sem posicao fresca (teste,
--    configuravel). Ofertas para TODOS os compativeis; aceite atomico
--    (um vencedor, some para os demais). Self-order permitido (teste do
--    proprio Carlos como cliente+profissional). Heartbeat ao listar
--    ofertas mantem presenca viva mesmo sem GPS novo. Janela de
--    re-despacho 24 h. Validade da oferta 60 -> 180 s (ASSUMPTION de
--    teste, configuravel pelo admin; raio/fresca idem).
-- 2) Fidelidade: desconto e SO do cliente. Profissional recebe o valor
--    normal cheio (preco_sem_fidelidade + espera); a plataforma cobre a
--    diferenca, registrada em subsidio_plataforma_ledger na conclusao
--    (fidelidade + indicacao, idempotente). Negociacao acordada: vale o
--    preco acordado (sem subsidio de fidelidade empilhado).
-- 3) Empresa: perfil/creditos/limite (minha_empresa_v12), favoritos de
--    endereco/profissional, veiculos salvos com documentos e troca
--    simples, detalhe do pedido/cancelar/tracking, servico em andamento
--    com dados reais, carteira so com movimentacoes reais.
begin;

-- ================= colunas/tabelas novas =================
alter table public.solicitacao add column if not exists
  preco_sem_fidelidade_centavos bigint;
alter table public.solicitacao add column if not exists
  fidelidade_subsidio_centavos bigint not null default 0
  check (fidelidade_subsidio_centavos >= 0);

alter table public.veiculo add column if not exists
  documentos_situacao text not null default 'pendente'
  check (documentos_situacao in ('pendente','aprovado','recusado','vencido'));
alter table public.veiculo add column if not exists documentos_validade date;
-- backfill de teste: veiculo que ja estava ativo era o aprovado em uso
update public.veiculo set documentos_situacao = 'aprovado'
 where ativo and documentos_situacao = 'pendente';

alter table public.oferta_despacho add column if not exists
  distancia_conhecida boolean not null default true;
alter table public.oferta_despacho add column if not exists nivel_despacho text
  check (nivel_despacho is null or nivel_despacho in
    ('fresco_raio','ampliado','online_sem_posicao_fresca'));

create table if not exists public.subsidio_plataforma_ledger (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null references public.solicitacao(id) on delete restrict,
  tipo text not null check (tipo in ('fidelidade','indicacao')),
  valor_centavos bigint not null check (valor_centavos > 0),
  chave_idempotencia text not null unique,
  descricao text,
  criado_em timestamptz not null default now(),
  unique (solicitacao_id, tipo)
);
create index if not exists subsidio_ledger_solicitacao_idx
  on public.subsidio_plataforma_ledger (solicitacao_id, criado_em);

create table if not exists public.favorito_endereco (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  rotulo text not null check (length(trim(rotulo)) between 1 and 60),
  endereco_texto text not null check (length(trim(endereco_texto)) >= 3),
  posicao geography(Point, 4326),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create unique index if not exists favorito_endereco_rotulo_uidx
  on public.favorito_endereco (pessoa_id, lower(trim(rotulo)));

create table if not exists public.favorito_profissional (
  pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  profissional_id uuid not null references public.perfil_profissional(id)
    on delete restrict,
  criado_em timestamptz not null default now(),
  primary key (pessoa_id, profissional_id)
);

do $$
declare t text;
begin
  foreach t in array array['subsidio_plataforma_ledger','favorito_endereco',
                           'favorito_profissional'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    if not exists (select 1 from pg_trigger
                    where tgname = t || '_escrita_servidor') then
      execute format('create trigger %I before insert or update or delete '
        || 'on public.%I for each row execute function '
        || 'public.bloquear_escrita_critica_app()', t || '_escrita_servidor', t);
    end if;
  end loop;
end $$;

-- backfill fidelidade (aproximacao historica; pedidos novos sao exatos):
-- subsidio = desconto_base x (1+dinamica). So ajusta valor do profissional
-- em pedidos ainda nao concluidos/cancelados e sem preco acordado.
update public.solicitacao set
  preco_sem_fidelidade_centavos = coalesce(preco_sem_fidelidade_centavos,
    preco_final_centavos + desconto_indicacao_centavos
    + round(fidelidade_desconto_centavos * (1 + dinamica_percentual/100))::bigint),
  fidelidade_subsidio_centavos = case
    when fidelidade_subsidio_centavos > 0 or preco_acordado_centavos is not null
      then fidelidade_subsidio_centavos
    else round(fidelidade_desconto_centavos
               * (1 + dinamica_percentual/100))::bigint end
 where preco_sem_fidelidade_centavos is null;
update public.solicitacao set
  valor_profissional_centavos = preco_sem_fidelidade_centavos + espera_valor_centavos
 where situacao in ('criada','ofertada','aceita','a_caminho_retirada',
                    'chegou_retirada','em_andamento')
   and preco_acordado_centavos is null
   and fidelidade_subsidio_centavos > 0
   and coalesce(valor_profissional_centavos,0)
       < preco_sem_fidelidade_centavos + espera_valor_centavos;

-- config despacho v12 (versionada; so acrescenta/ajusta defaults de teste)
do $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb; v_nova integer;
begin
  select id into v_admin from public.admin_usuario
    where papel = 'administrador' and ativo order by criado_em limit 1;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:despacho'));
  select * into v_atual from public.configuracao_sistema
    where chave = 'despacho' and vigente_desde <= now()
    order by versao desc limit 1;
  if v_atual.id is not null and not (v_atual.valor ? 'presenca_maxima_s') then
    v_valor := v_atual.valor || jsonb_build_object(
      'presenca_maxima_s', 1800,
      'raio_ampliado_m', 15000,
      'permitir_oferta_sem_posicao_fresca', true,
      'despacho_ampliado_imediato', true,
      'janela_redespacho_horas', 24,
      'validade_oferta_s', case
        when coalesce((v_atual.valor->>'validade_oferta_s')::integer,60) <= 60
        then 180 else (v_atual.valor->>'validade_oferta_s')::integer end,
      'observacao_v12', 'Despacho em niveis (fresco/raio, ampliado, online '
        || 'sem posicao fresca no teste). ASSUMPTION de teste configuravel '
        || 'pelo admin: validade 180 s, presenca maxima 1800 s, raio '
        || 'ampliado 15 km, janela de re-despacho 24 h.');
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'despacho';
    insert into public.configuracao_sistema
      (chave, versao, valor, vigente_desde, criado_por, motivo)
    values ('despacho', v_nova, v_valor, now(), v_admin,
      '129 v12: despacho em niveis anti-pedido-preso (teste)');
  end if;
end $$;

-- ================= preco/fidelidade exatos =================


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
  v_final bigint; v_sem_fid bigint; v_versao integer; v_din_versao integer;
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
  v_sem_fid := round(v_base * (1 + v_din/100))::bigint; -- valor normal cheio (profissional)
  return jsonb_build_object('preco_final_centavos', v_final,
    'preco_sem_fidelidade_centavos', v_sem_fid,
    'preco_normal_centavos', v_sem_fid,
    'fidelidade_subsidio_centavos', greatest(v_sem_fid - v_final, 0),
    'preco_base_centavos', v_base,
    'dinamica_percentual', round(v_din,3), 'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'fidelidade_percentual', v_desc_pct,
    'regra_tarifaria_versao', v_versao, 'dinamica_versao', v_din_versao,
    'ida_volta', coalesce(p_ida_volta,false),
    'faixa_dinamica', v_faixa, 'profissionais_online_regiao', v_online,
    'pedidos_pendentes_regiao', v_pendentes, 'razao_demanda', round(v_razao,3));
end $$;

create or replace function public.prever_preco_v10(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id();
  v_empresa uuid := public.empresa_atual_id();
  v_concluidos integer := 0; v_preco jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_perfil is null and v_empresa is null and not public.eh_admin() then
    raise exception 'perfil_passageiro_necessario'; end if;
  if p_tipo = 'entrega_empresarial' and v_empresa is not null then
    v_concluidos := public.empresa_concluidos_v11(v_empresa);
  elsif v_perfil is not null then
    select pedidos_concluidos into v_concluidos
      from public.perfil_passageiro where id = v_perfil;
  end if;
  v_preco := public.calcular_preco_v10_em(p_tipo,p_veiculo,p_modalidade,
    p_distancia_m,v_concluidos,now(),coalesce(p_ida_volta,false),null,false,
    p_retirada_lat,p_retirada_lng,null,null);
  return jsonb_build_object(
    'preco_final_centavos',(v_preco->>'preco_final_centavos')::bigint,
    'fidelidade_desconto_centavos',(v_preco->>'fidelidade_desconto_centavos')::bigint,
    'preco_sem_fidelidade_centavos',(v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    'preco_original_centavos',(v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    'fidelidade_subsidio_centavos',(v_preco->>'fidelidade_subsidio_centavos')::bigint,
    'economia_fidelidade_centavos',(v_preco->>'fidelidade_subsidio_centavos')::bigint,
    'regra_tarifaria_versao',(v_preco->>'regra_tarifaria_versao')::integer,
    'dinamica_versao',(v_preco->>'dinamica_versao')::integer,
    'ida_volta',coalesce(p_ida_volta,false));
end $$;

create or replace function public.prever_preco_v11(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select public.prever_preco_v10(p_tipo,p_veiculo,p_modalidade,p_distancia_m,
    p_ida_volta,p_retirada_lat,p_retirada_lng)
$$;

create or replace function public.atualizar_config_despacho(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype; v_valor jsonb; v_nova integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida'; end if;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:despacho'));
  select * into v_atual from public.configuracao_sistema
    where chave='despacho' and vigente_desde <= now() order by versao desc limit 1;
  v_valor := coalesce(v_atual.valor,'{}'::jsonb) || p_config;
  if coalesce((v_valor->>'raio_m')::integer,5000) not between 500 and 50000
     or coalesce((v_valor->>'validade_oferta_s')::integer,60) not between 10 and 3600
     or coalesce((v_valor->>'presenca_fresca_s')::integer,180) not between 30 and 3600
     or coalesce((v_valor->>'negociacao_validade_s')::integer,120) not between 10 and 3600
     or coalesce((v_valor->>'negociacao_contraproposta_max_percentual_referencia')::numeric,110)
        not between 100 and 200
     or coalesce((v_valor->>'presenca_maxima_s')::integer,1800) not between 60 and 86400
     or coalesce((v_valor->>'raio_ampliado_m')::integer,15000) not between 500 and 100000
     or coalesce((v_valor->>'janela_redespacho_horas')::integer,24) not between 1 and 168 then
    raise exception 'despacho_fora_limites'; end if;
  if v_valor = v_atual.valor then
    return jsonb_build_object('versao',v_atual.versao,'repetida',true,'config',v_valor);
  end if;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='despacho';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('despacho',v_nova,v_valor,now(),v_admin,'126 v11: config despacho pelo administrador')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_despacho','configuracao_sistema',v_id,
    v_atual.valor, v_valor, 'funcao_servidor');
  return jsonb_build_object('versao',v_nova,'repetida',false,'config',v_valor);
end $$;

-- ================= despacho v12 (niveis, anti-preso) =================
-- compativel = aprovado + online (qualquer flag; sincronizadas) + livre
-- (em_servico so bloqueia com servico ativo de verdade) + preferencia +
-- veiculo salvo do tipo com documentos aprovados e em dia (ativo ou nao).
-- Self-order permitido de proposito (teste do proprio Carlos).
create or replace function public.profissional_compativel_v12(
  p_profissional_id uuid, p_solicitacao_id uuid)
returns boolean language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then return false; end if;
  return exists (
    select 1
    from public.perfil_profissional pp
    left join public.presenca_profissional pr on pr.profissional_id = pp.id
    where pp.id = p_profissional_id
      and pp.situacao_aprovacao = 'aprovado'
      and (pp.online or coalesce(pr.online, false))
      and not (coalesce(pr.em_servico, false) and exists (
        select 1 from public.solicitacao s2
         where s2.id = pr.solicitacao_atual_id
           and s2.profissional_id = pp.id
           and s2.situacao in ('aceita','a_caminho_retirada',
                               'chegou_retirada','em_andamento')))
      and (pp.preferencia_servico = 'ambos'
           or (v_sol.tipo = 'corrida' and pp.preferencia_servico = 'passageiros')
           or (v_sol.tipo <> 'corrida' and pp.preferencia_servico = 'entregas'))
      and exists (select 1 from public.veiculo v
                   where v.profissional_id = pp.id
                     and v.tipo = v_sol.veiculo
                     and v.documentos_situacao = 'aprovado'
                     and (v.documentos_validade is null
                          or v.documentos_validade >= current_date)));
end $$;

-- compatibilidade de assinatura v11 (aceite usa p_exigir_presenca=false)
create or replace function public.profissional_elegivel_v11(
  p_profissional_id uuid, p_solicitacao_id uuid,
  p_exigir_presenca boolean default true)
returns boolean language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_cfg jsonb := public.config_atual_v11('despacho');
  v_raio integer := coalesce((v_cfg->>'raio_m')::integer, 5000);
  v_fresca integer := coalesce((v_cfg->>'presenca_fresca_s')::integer, 180);
  v_sol public.solicitacao%rowtype;
begin
  if not public.profissional_compativel_v12(p_profissional_id, p_solicitacao_id)
  then return false; end if;
  if not coalesce(p_exigir_presenca, true) then return true; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  return exists (select 1 from public.presenca_profissional pr
    where pr.profissional_id = p_profissional_id and pr.posicao is not null
      and pr.atualizado_em >= now() - make_interval(secs => v_fresca)
      and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio));
end $$;

create or replace function public.despachar_automatico_v11(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype;
  v_cfg jsonb := public.config_atual_v11('despacho');
  v_validade integer := coalesce((v_cfg->>'validade_oferta_s')::integer, 180);
  v_raio integer := coalesce((v_cfg->>'raio_m')::integer, 5000);
  v_fresca integer := coalesce((v_cfg->>'presenca_fresca_s')::integer, 180);
  v_maxima integer := coalesce((v_cfg->>'presenca_maxima_s')::integer, 1800);
  v_raio_amp integer := coalesce((v_cfg->>'raio_ampliado_m')::integer, 15000);
  v_sem_pos boolean := coalesce(
    (v_cfg->>'permitir_oferta_sem_posicao_fresca')::boolean, true);
  v_imediato boolean := coalesce(
    (v_cfg->>'despacho_ampliado_imediato')::boolean, true);
  v_criadas integer := 0; v_prof record; v_oferta uuid;
  v_expira timestamptz; v_tem_fresco boolean;
begin
  select * into v_sol from public.solicitacao
   where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  update public.oferta_despacho set resposta = 'expirada', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and resposta = 'pendente'
     and expira_em <= now();
  update public.negociacao_oferta set situacao = 'expirada', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and situacao = 'pendente'
     and expira_em <= now();
  if v_sol.situacao not in ('criada','ofertada') then
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', v_sol.situacao, 'ofertas_criadas', 0);
  end if;
  if v_sol.negociacao_ativa and v_sol.negociacao_situacao in
       ('aguardando_profissional','contraproposta_pendente')
     and v_sol.negociacao_expira_em is not null
     and v_sol.negociacao_expira_em <= now()
     and not exists (select 1 from public.negociacao_oferta
                      where solicitacao_id = p_solicitacao_id
                        and situacao = 'pendente'
                        and autor_tipo = 'profissional') then
    update public.oferta_despacho set resposta = 'expirada', respondida_em = now()
     where solicitacao_id = p_solicitacao_id and resposta = 'pendente';
    update public.solicitacao set situacao = 'expirada_sem_aceite',
      negociacao_situacao = 'expirada', atualizado_em = now()
     where id = p_solicitacao_id;
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, detalhe)
    values (p_solicitacao_id, 'negociacao_expirada', 'sistema',
      jsonb_build_object('versao_rpc','v12'));
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', 'expirada_sem_aceite', 'ofertas_criadas', 0,
      'negociacao_situacao', 'expirada');
  end if;

  -- candidatos compativeis com nivel; quem recusou nao recebe de novo
  v_expira := now() + make_interval(secs => v_validade);
  select exists (
    select 1 from public.perfil_profissional pp
    left join public.presenca_profissional pr on pr.profissional_id = pp.id
    where public.profissional_compativel_v12(pp.id, p_solicitacao_id)
      and pr.posicao is not null
      and pr.atualizado_em >= now() - make_interval(secs => v_fresca)
      and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio)
      and not exists (select 1 from public.oferta_despacho o
                       where o.solicitacao_id = p_solicitacao_id
                         and o.profissional_id = pp.id
                         and o.resposta in ('pendente','recusada','aceita'))
  ) into v_tem_fresco;

  for v_prof in
    select pp.id as profissional_id, pp.pessoa_id,
      case when pr.posicao is null then null
           else round(st_distance(pr.posicao, v_sol.origem_posicao))::integer
      end as distancia_m,
      case
        when pr.posicao is not null
         and pr.atualizado_em >= now() - make_interval(secs => v_fresca)
         and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio)
          then 'fresco_raio'
        when pr.posicao is not null
         and pr.atualizado_em >= now() - make_interval(secs => v_maxima)
         and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio_amp)
          then 'ampliado'
        when v_sem_pos then 'online_sem_posicao_fresca'
        else null end as nivel
    from public.perfil_profissional pp
    left join public.presenca_profissional pr on pr.profissional_id = pp.id
    where public.profissional_compativel_v12(pp.id, p_solicitacao_id)
      and not exists (select 1 from public.oferta_despacho o
                       where o.solicitacao_id = p_solicitacao_id
                         and o.profissional_id = pp.id
                         and o.resposta in ('pendente','recusada','aceita'))
    order by distancia_m nulls last
  loop
    continue when v_prof.nivel is null;
    -- ampliado/sem-posicao so entra na hora se configurado ou se nao ha
    -- ninguem fresco compativel (evita ruido com frota grande)
    continue when v_prof.nivel <> 'fresco_raio'
              and not v_imediato and v_tem_fresco;
    insert into public.oferta_despacho
      (solicitacao_id, profissional_id, distancia_retirada_m,
       distancia_conhecida, nivel_despacho, expira_em)
    values (p_solicitacao_id, v_prof.profissional_id,
      coalesce(v_prof.distancia_m, 0), v_prof.distancia_m is not null,
      v_prof.nivel, v_expira)
    returning id into v_oferta;
    v_criadas := v_criadas + 1;
    perform public.enfileirar_push_v11(v_prof.pessoa_id, 'nova_oferta',
      jsonb_build_object('solicitacao_id', p_solicitacao_id,
        'oferta_id', v_oferta, 'tipo', v_sol.tipo,
        'valor_profissional_centavos',
          coalesce(v_sol.valor_profissional_centavos, v_sol.preco_final_centavos),
        'preco_final_centavos', v_sol.preco_final_centavos,
        'negociacao_ativa', v_sol.negociacao_ativa,
        'nivel_despacho', v_prof.nivel, 'expira_em', v_expira));
  end loop;

  if v_criadas > 0 or exists (select 1 from public.oferta_despacho
      where solicitacao_id = p_solicitacao_id and resposta = 'pendente'
        and expira_em > now()) then
    update public.solicitacao set situacao = 'ofertada',
      oferta_expira_em = greatest(coalesce(oferta_expira_em, v_expira), v_expira),
      atualizado_em = now()
     where id = p_solicitacao_id;
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, detalhe)
    values (p_solicitacao_id, 'despacho_automatico', 'sistema',
      jsonb_build_object('ofertas_criadas', v_criadas, 'raio_m', v_raio,
        'raio_ampliado_m', v_raio_amp, 'validade_s', v_validade,
        'versao_rpc', 'v12'));
  end if;
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', (select situacao from public.solicitacao
                  where id = p_solicitacao_id),
    'ofertas_criadas', v_criadas,
    'ofertas_pendentes', (select count(*)::integer from public.oferta_despacho
      where solicitacao_id = p_solicitacao_id and resposta = 'pendente'
        and expira_em > now()),
    'raio_m', v_raio, 'raio_ampliado_m', v_raio_amp,
    'validade_oferta_s', v_validade, 'versao_rpc', 'v12');
end $$;

create or replace function public.despachar_pendentes_profissional_v11(
  p_profissional_id uuid)
returns integer language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol record; v_total integer := 0; v_r jsonb;
  v_horas integer := coalesce((public.config_atual_v11('despacho')
    ->>'janela_redespacho_horas')::integer, 24);
begin
  for v_sol in select id from public.solicitacao
    where situacao in ('criada','ofertada')
      and criada_em >= now() - make_interval(hours => v_horas)
    order by criada_em desc limit 50
  loop
    v_r := public.despachar_automatico_v11(v_sol.id);
    v_total := v_total + coalesce((v_r->>'ofertas_criadas')::integer, 0);
  end loop;
  return v_total;
end $$;

-- diagnostico: por que ninguem recebeu? (dono: resumo; admin: detalhe)
create or replace function public.diagnostico_despacho_v12(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_cfg jsonb;
  v_desp jsonb; v_lista jsonb; v_resumo jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if not (public.eh_admin()
      or v_sol.solicitado_por = public.pessoa_atual_id()
      or v_sol.profissional_id = public.perfil_profissional_atual_id()) then
    raise exception 'sem_permissao'; end if;
  v_desp := public.despachar_automatico_v11(p_solicitacao_id);
  v_cfg := public.config_atual_v11('despacho');
  select coalesce(jsonb_agg(x order by x->>'profissional_nome'), '[]'::jsonb),
         coalesce(jsonb_object_agg(motivo, qtd), '{}'::jsonb)
    into v_lista, v_resumo
  from (
    select jsonb_build_object(
      'profissional_id', pp.id, 'profissional_nome', pe.nome,
      'aprovado', pp.situacao_aprovacao = 'aprovado',
      'online_perfil', pp.online,
      'online_presenca', coalesce(pr.online, false),
      'em_servico', coalesce(pr.em_servico, false),
      'preferencia_servico', pp.preferencia_servico,
      'preferencia_compativel', pp.preferencia_servico = 'ambos'
        or (v_sol.tipo = 'corrida' and pp.preferencia_servico = 'passageiros')
        or (v_sol.tipo <> 'corrida' and pp.preferencia_servico = 'entregas'),
      'veiculo_compativel_aprovado', exists (
        select 1 from public.veiculo v where v.profissional_id = pp.id
          and v.tipo = v_sol.veiculo and v.documentos_situacao = 'aprovado'
          and (v.documentos_validade is null
               or v.documentos_validade >= current_date)),
      'veiculos', (select coalesce(jsonb_agg(jsonb_build_object(
          'tipo', v.tipo, 'placa', v.placa, 'ativo', v.ativo,
          'documentos_situacao', v.documentos_situacao,
          'documentos_validade', v.documentos_validade)
          order by v.ativo desc), '[]'::jsonb)
        from public.veiculo v where v.profissional_id = pp.id),
      'tem_posicao', pr.posicao is not null,
      'presenca_idade_s', case when pr.atualizado_em is null then null
        else greatest(0, floor(extract(epoch
          from (now() - pr.atualizado_em)))::integer) end,
      'distancia_retirada_m', case when pr.posicao is null then null
        else round(st_distance(pr.posicao, v_sol.origem_posicao))::integer end,
      'mesmo_dono', pp.pessoa_id = v_sol.solicitado_por,
      'compativel', public.profissional_compativel_v12(pp.id, v_sol.id),
      'oferta', (select jsonb_build_object('resposta', o.resposta,
          'expira_em', o.expira_em, 'nivel_despacho', o.nivel_despacho)
        from public.oferta_despacho o
        where o.solicitacao_id = v_sol.id and o.profissional_id = pp.id
        order by o.ofertada_em desc limit 1),
      'motivo', case
        when pp.situacao_aprovacao <> 'aprovado' then 'nao_aprovado'
        when not (pp.online or coalesce(pr.online,false)) then 'offline'
        when not public.profissional_compativel_v12(pp.id, v_sol.id)
          then 'incompativel_preferencia_veiculo_ou_em_servico'
        when exists (select 1 from public.oferta_despacho o
          where o.solicitacao_id = v_sol.id and o.profissional_id = pp.id
            and o.resposta = 'pendente' and o.expira_em > now())
          then 'oferta_pendente'
        when exists (select 1 from public.oferta_despacho o
          where o.solicitacao_id = v_sol.id and o.profissional_id = pp.id
            and o.resposta = 'recusada') then 'recusou_sem_punicao'
        else 'elegivel_sem_oferta' end) as x,
      case
        when pp.situacao_aprovacao <> 'aprovado' then 'nao_aprovado'
        when not (pp.online or coalesce(pr.online,false)) then 'offline'
        when not public.profissional_compativel_v12(pp.id, v_sol.id)
          then 'incompativel_preferencia_veiculo_ou_em_servico'
        when exists (select 1 from public.oferta_despacho o
          where o.solicitacao_id = v_sol.id and o.profissional_id = pp.id
            and o.resposta = 'pendente' and o.expira_em > now())
          then 'oferta_pendente'
        when exists (select 1 from public.oferta_despacho o
          where o.solicitacao_id = v_sol.id and o.profissional_id = pp.id
            and o.resposta = 'recusada') then 'recusou_sem_punicao'
        else 'elegivel_sem_oferta' end as motivo,
      1 as qtd
    from public.perfil_profissional pp
    join public.pessoa pe on pe.id = pp.pessoa_id
    left join public.presenca_profissional pr on pr.profissional_id = pp.id
  ) t;
  -- resumo agregado de verdade (contagem por motivo)
  select coalesce(jsonb_object_agg(motivo, qtd), '{}'::jsonb) into v_resumo
  from (select x->>'motivo' as motivo, count(*)::integer as qtd
        from jsonb_array_elements(v_lista) x group by 1) s;
  return jsonb_build_object(
    'solicitacao_id', v_sol.id,
    'situacao', (select situacao from public.solicitacao where id = v_sol.id),
    'tipo', v_sol.tipo, 'veiculo', v_sol.veiculo,
    'criada_em', v_sol.criada_em,
    'despacho', v_desp,
    'config', jsonb_build_object(
      'raio_m', (v_cfg->>'raio_m')::integer,
      'raio_ampliado_m', (v_cfg->>'raio_ampliado_m')::integer,
      'presenca_fresca_s', (v_cfg->>'presenca_fresca_s')::integer,
      'presenca_maxima_s', (v_cfg->>'presenca_maxima_s')::integer,
      'validade_oferta_s', (v_cfg->>'validade_oferta_s')::integer,
      'permitir_oferta_sem_posicao_fresca',
        (v_cfg->>'permitir_oferta_sem_posicao_fresca')::boolean),
    'resumo_motivos', v_resumo,
    'profissionais', case when public.eh_admin() then v_lista
                          else '[]'::jsonb end,
    'detalhe_somente_admin', not public.eh_admin());
end $$;

-- heartbeat de presenca (app aberto/servico): mantem online vivo, com ou
-- sem GPS novo; sincroniza as duas flags.
create or replace function public.presenca_profissional_v12(
  p_lat double precision default null, p_lng double precision default null,
  p_precisao_m integer default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v_desp integer;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if (p_lat is null) <> (p_lng is null)
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  insert into public.presenca_profissional
    (profissional_id, online, posicao, precisao_m, atualizado_em)
  values (v_prof, true,
    case when p_lat is null then null
         else st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography end,
    p_precisao_m, now())
  on conflict (profissional_id) do update set
    online = true,
    posicao = coalesce(excluded.posicao, public.presenca_profissional.posicao),
    precisao_m = coalesce(excluded.precisao_m,
                          public.presenca_profissional.precisao_m),
    atualizado_em = now();
  update public.perfil_profissional set online = true where id = v_prof;
  v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  return jsonb_build_object('perfil_profissional_id', v_prof, 'online', true,
    'atualizado_em', now(), 'ofertas_despachadas', v_desp);
end $$;

-- listar ofertas: heartbeat + valor que o profissional recebe (cheio)
create or replace function public.listar_ofertas_profissional()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v jsonb; v_pos geography; v_online boolean;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select online into v_online from public.perfil_profissional where id = v_prof;
  if coalesce(v_online, false) then
    -- polling = app vivo: renova presenca (posicao antiga continua antiga
    -- para distancia, mas o profissional nao some do despacho)
    insert into public.presenca_profissional (profissional_id, online, atualizado_em)
    values (v_prof, true, now())
    on conflict (profissional_id) do update
      set online = true, atualizado_em = now();
  end if;
  perform public.despachar_pendentes_profissional_v11(v_prof);
  select posicao into v_pos from public.presenca_profissional
    where profissional_id = v_prof;
  select coalesce(jsonb_agg(jsonb_build_object(
      'oferta_id', o.id, 'solicitacao_id', s.id, 'tipo', s.tipo,
      'veiculo', s.veiculo, 'modalidade_empresarial', s.modalidade_empresarial,
      'origem_texto', s.origem_texto, 'destino_texto', s.destino_texto,
      'origem_lat', st_y(s.origem_posicao::geometry),
      'origem_lng', st_x(s.origem_posicao::geometry),
      'destino_lat', st_y(s.destino_posicao::geometry),
      'destino_lng', st_x(s.destino_posicao::geometry),
      'passageiro_lat', s.passageiro_lat, 'passageiro_lng', s.passageiro_lng,
      'passageiro_precisao_m', s.passageiro_precisao_m,
      'ida_volta', s.ida_volta, 'paradas', public.paradas_json_v7(s.id),
      'objeto_descricao', s.objeto_descricao, 'objeto_peso_g', s.objeto_peso_g,
      'passageiros_qtd', s.passageiros_qtd,
      'distancia_rota_m', s.distancia_rota_m,
      'distancia_retirada_m', case when o.distancia_conhecida
        then o.distancia_retirada_m else null end,
      'distancia_conhecida', o.distancia_conhecida,
      'nivel_despacho', o.nivel_despacho,
      'distancia_profissional_retirada_m', case when v_pos is null then null
        else round(st_distance(v_pos, s.origem_posicao))::integer end,
      'preco_final_centavos', s.preco_final_centavos,
      'valor_profissional_centavos',
        coalesce(s.valor_profissional_centavos, s.preco_final_centavos),
      'solicitante_nome', (select pe.nome from public.pessoa pe
        where pe.id = s.solicitado_por),
      'empresa_nome', (select e.razao_social from public.empresa e
        where e.id = s.empresa_id),
      'mesmo_dono_teste', s.solicitado_por = (select pessoa_id
        from public.perfil_profissional where id = v_prof),
      'negociacao_ativa', s.negociacao_ativa,
      'negociacao_situacao', s.negociacao_situacao,
      'oferta_cliente_centavos', s.oferta_cliente_centavos,
      'preco_referencia_centavos', s.preco_referencia_centavos,
      'valores_rapidos_contraproposta', case when s.negociacao_ativa
        then public.valores_rapidos_negociacao_v11(
          s.oferta_cliente_centavos, s.preco_referencia_centavos)
        else '[]'::jsonb end,
      'negociacao_expira_em', s.negociacao_expira_em,
      'espera_tipo', s.espera_tipo,
      'criada_em', s.criada_em,
      'expira_em', o.expira_em) order by o.ofertada_em), '[]'::jsonb)
    into v
  from public.oferta_despacho o
  join public.solicitacao s on s.id = o.solicitacao_id
  where o.profissional_id = v_prof and o.resposta = 'pendente'
    and o.expira_em > now() and s.situacao in ('criada','ofertada');
  return jsonb_build_object('ofertas', v);
end $$;



create or replace function public.aceitar_profissional_v11(
  p_solicitacao_id uuid, p_profissional_id uuid, p_preco_acordado bigint default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_veiculo uuid;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.situacao not in ('criada','ofertada') or v_sol.profissional_id is not null then
    raise exception 'solicitacao_indisponivel'; end if;
  if not public.profissional_elegivel_v11(p_profissional_id, p_solicitacao_id, false) then
    raise exception 'profissional_nao_elegivel'; end if;
  select id into v_veiculo from public.veiculo
   where profissional_id = p_profissional_id and tipo = v_sol.veiculo
     and documentos_situacao = 'aprovado'
     and (documentos_validade is null or documentos_validade >= current_date)
   order by ativo desc, criado_em limit 1;
  if v_veiculo is null then raise exception 'veiculo_compativel_nao_encontrado'; end if;
  update public.oferta_despacho set resposta = 'aceita', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and profissional_id = p_profissional_id
     and resposta = 'pendente';
  if not found then
    insert into public.oferta_despacho
      (solicitacao_id, profissional_id, distancia_retirada_m, expira_em, resposta, respondida_em)
    values (p_solicitacao_id, p_profissional_id, 0, now() + interval '1 minute',
      'aceita', now());
  end if;
  update public.oferta_despacho set resposta = 'substituida', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and resposta = 'pendente';
  update public.negociacao_oferta set situacao = 'substituida', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and situacao = 'pendente'
     and not (autor_tipo = 'profissional' and profissional_id = p_profissional_id
              and p_preco_acordado is not null
              and valor_centavos = p_preco_acordado);
  update public.solicitacao set situacao = 'aceita',
    profissional_id = p_profissional_id, veiculo_id = v_veiculo, aceita_em = now(),
    preco_final_centavos = coalesce(p_preco_acordado, preco_final_centavos)
      - desconto_indicacao_centavos * 0, -- desconto ja aplicado na criacao
    preco_acordado_centavos = coalesce(p_preco_acordado, preco_acordado_centavos),
    valor_profissional_centavos = coalesce(p_preco_acordado,
      valor_profissional_centavos, preco_final_centavos),
    negociacao_situacao = case when negociacao_ativa then 'acordada'
                               else negociacao_situacao end,
    fidelidade_subsidio_centavos = case when p_preco_acordado is not null
      then 0 else fidelidade_subsidio_centavos end,
    atualizado_em = now()
   where id = p_solicitacao_id;
  -- na negociacao acordada o cliente paga o acordado (sem desconto indicacao
  -- empilhado: desconto aplicado na criacao e devolvido ao saldo disponivel)
  if p_preco_acordado is not null and v_sol.desconto_indicacao_centavos > 0 then
    update public.solicitacao set desconto_indicacao_centavos = 0,
      preco_final_centavos = p_preco_acordado where id = p_solicitacao_id;
    update public.indicacao set desconto_disponivel_centavos =
        desconto_disponivel_centavos + v_sol.desconto_indicacao_centavos,
      desconto_usado_em = null, desconto_solicitacao_id = null,
      situacao = 'beneficio_liberado'
     where desconto_solicitacao_id = p_solicitacao_id;
  end if;
  -- troca simples: o veiculo compativel usado vira o ativo (placa exibida)
  update public.veiculo set ativo = (id = v_veiculo), atualizado_em = now()
   where profissional_id = p_profissional_id and ativo <> (id = v_veiculo);
  insert into public.presenca_profissional
    (profissional_id, online, em_servico, solicitacao_atual_id)
  values (p_profissional_id, true, true, p_solicitacao_id)
  on conflict (profissional_id) do update set em_servico = true,
    solicitacao_atual_id = excluded.solicitacao_atual_id, atualizado_em = now();
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (p_solicitacao_id, 'aceita', 'sistema', null,
    jsonb_build_object('profissional_id', p_profissional_id,
      'preco_acordado_centavos', p_preco_acordado, 'versao_rpc', 'v11'));
  perform public.enfileirar_push_v11(v_sol.solicitado_por, 'profissional_aceitou',
    jsonb_build_object('solicitacao_id', p_solicitacao_id));
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', 'aceita', 'profissional_id', p_profissional_id,
    'preco_final_centavos', (select preco_final_centavos from public.solicitacao
                              where id = p_solicitacao_id));
end $$;

create or replace function public.responder_oferta(p_oferta_id uuid, p_aceitar boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_of public.oferta_despacho%rowtype; v_sol public.solicitacao%rowtype; v_r jsonb;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_of from public.oferta_despacho where id = p_oferta_id;
  if not found or v_of.profissional_id <> v_prof then
    raise exception 'oferta_nao_encontrada'; end if;
  select * into v_sol from public.solicitacao where id = v_of.solicitacao_id for update;
  select * into v_of from public.oferta_despacho where id = p_oferta_id for update;
  if v_of.resposta <> 'pendente' then
    -- repeticao idempotente do proprio aceite
    if p_aceitar and v_of.resposta = 'aceita'
       and v_sol.profissional_id = v_prof then
      return jsonb_build_object('resposta','aceita',
        'solicitacao_id', v_of.solicitacao_id, 'repetida', true);
    end if;
    if not p_aceitar and v_of.resposta = 'recusada' then
      return jsonb_build_object('resposta','recusada','repetida',true);
    end if;
    raise exception 'oferta_nao_pendente';
  end if;
  if v_of.expira_em <= now() then
    update public.oferta_despacho set resposta='expirada', respondida_em=now()
     where id = p_oferta_id;
    raise exception 'oferta_expirada';
  end if;
  if not p_aceitar then
    update public.oferta_despacho set resposta='recusada', respondida_em=now()
     where id = p_oferta_id;
    update public.negociacao_oferta set situacao='recusada', respondida_em=now()
     where solicitacao_id = v_of.solicitacao_id and profissional_id = v_prof
       and situacao = 'pendente';
    insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
    values (v_of.solicitacao_id, 'oferta_recusada_sem_punicao', 'pessoa',
      public.pessoa_atual_id());
    return jsonb_build_object('resposta','recusada','punicao',false);
  end if;
  if v_sol.negociacao_ativa and v_sol.negociacao_situacao in
       ('aguardando_profissional','contraproposta_pendente') then
    if v_sol.negociacao_expira_em is not null and v_sol.negociacao_expira_em <= now() then
      raise exception 'negociacao_expirada'; end if;
    -- aceitar a oferta do cliente: acordado = oferta do cliente
    update public.negociacao_oferta set situacao='aceita', respondida_em=now()
     where solicitacao_id = v_of.solicitacao_id and autor_tipo='cliente'
       and situacao='pendente';
    v_r := public.aceitar_profissional_v11(v_of.solicitacao_id, v_prof,
      v_sol.oferta_cliente_centavos);
  else
    v_r := public.aceitar_profissional_v11(v_of.solicitacao_id, v_prof, null);
  end if;
  return jsonb_build_object('resposta','aceita',
    'solicitacao_id', v_of.solicitacao_id,
    'preco_final_centavos', (v_r->>'preco_final_centavos')::bigint);
end $$;

create or replace function public.criar_solicitacao_v11(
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
  p_passageiro_precisao_m integer default null,
  p_negociacao_oferta_centavos bigint default null,
  p_espera_tipo text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_perfil uuid := public.perfil_passageiro_atual_id();
  v_preco jsonb; v_id uuid; v_exist uuid; v_concluidos integer; v_qtd integer;
  v_dest_texto text := p_destino_texto;
  v_dest_lat double precision := p_destino_lat;
  v_dest_lng double precision := p_destino_lng;
  v_referencia bigint; v_final bigint; v_espera text;
  v_cfg jsonb := public.config_atual_v11('despacho');
  v_neg_validade integer := coalesce((v_cfg->>'negociacao_validade_s')::integer,120);
  v_desconto bigint := 0; v_despacho jsonb; v_neg_expira timestamptz;
begin
  if v_pessoa is null or v_perfil is null then
    raise exception 'perfil_passageiro_necessario'; end if;
  if p_tipo = 'entrega_empresarial' then
    raise exception 'usar_criar_solicitacao_empresa_v11'; end if;
  if p_tipo not in ('corrida','entrega_pf') then raise exception 'tipo_invalido'; end if;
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
  v_espera := coalesce(p_espera_tipo,
    case when p_tipo='corrida' then 'passageiro' else 'entrega' end);
  if v_espera not in ('passageiro','entrega','presencial_banco_cartorio') then
    raise exception 'espera_tipo_invalido'; end if;
  if v_espera = 'presencial_banco_cartorio' and p_tipo = 'corrida' then
    raise exception 'espera_presencial_somente_entrega'; end if;
  if p_negociacao_oferta_centavos is not null then
    if p_tipo <> 'corrida' then
      raise exception 'negociacao_somente_corrida_economica'; end if;
    if p_negociacao_oferta_centavos <= 0 then
      raise exception 'oferta_negociacao_invalida'; end if;
  end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id,
        'preco_final_centavos', preco_final_centavos,
        'preco_referencia_centavos', preco_referencia_centavos,
        'situacao', situacao, 'negociacao_ativa', negociacao_ativa,
        'negociacao_situacao', negociacao_situacao,
        'oferta_cliente_centavos', oferta_cliente_centavos,
        'desconto_indicacao_centavos', desconto_indicacao_centavos,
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
  select pedidos_concluidos into v_concluidos
    from public.perfil_passageiro where id = v_perfil;
  v_preco := public.calcular_preco_v10_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_rota_m, v_concluidos, now(), coalesce(p_ida_volta,false), null, false,
    p_origem_lat, p_origem_lng, null, null);
  v_referencia := (v_preco->>'preco_final_centavos')::bigint;
  if p_negociacao_oferta_centavos is not null
     and p_negociacao_oferta_centavos > v_referencia then
    raise exception 'oferta_acima_preco_referencia'; end if;
  v_final := coalesce(p_negociacao_oferta_centavos, v_referencia);
  v_neg_expira := case when p_negociacao_oferta_centavos is null then null
    else now() + make_interval(secs => v_neg_validade) end;
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    solicitante_passageiro_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    preco_referencia_centavos, valor_profissional_centavos,
    preco_sem_fidelidade_centavos, fidelidade_subsidio_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, objeto_descricao, objeto_peso_g,
    passageiros_qtd, chave_idempotencia, ida_volta,
    passageiro_lat, passageiro_lng, passageiro_precisao_m, passageiro_posicao_em,
    negociacao_ativa, negociacao_situacao, oferta_cliente_centavos,
    negociacao_expira_em, espera_tipo)
  values (p_tipo, p_veiculo, null, v_perfil, v_pessoa,
    p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, v_final, v_referencia,
    case when p_negociacao_oferta_centavos is not null then v_final
         else (v_preco->>'preco_sem_fidelidade_centavos')::bigint end,
    (v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    case when p_negociacao_oferta_centavos is not null then 0
         else (v_preco->>'fidelidade_subsidio_centavos')::bigint end,
    (v_preco->>'regra_tarifaria_versao')::integer,
    (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    'individual', p_objeto_descricao, p_objeto_peso_g, p_passageiros_qtd,
    p_chave_idempotencia, coalesce(p_ida_volta,false),
    p_passageiro_lat, p_passageiro_lng, p_passageiro_precisao_m,
    case when p_passageiro_lat is null then null else now() end,
    p_negociacao_oferta_centavos is not null,
    case when p_negociacao_oferta_centavos is null then null
         else 'aguardando_profissional' end,
    p_negociacao_oferta_centavos, v_neg_expira, v_espera)
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  if p_negociacao_oferta_centavos is not null then
    insert into public.negociacao_oferta (solicitacao_id, autor_tipo,
      valor_centavos, chave_idempotencia, expira_em)
    values (v_id, 'cliente', p_negociacao_oferta_centavos,
      'cliente:' || v_id::text, v_neg_expira);
  else
    v_desconto := public.aplicar_desconto_indicacao_v11(v_id);
  end if;
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'negociacao_ativa',
      p_negociacao_oferta_centavos is not null, 'espera_tipo', v_espera,
      'versao_rpc', 'v11'));
  v_despacho := public.despachar_automatico_v11(v_id);
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (select preco_final_centavos from public.solicitacao
                              where id=v_id),
    'preco_referencia_centavos', v_referencia,
    'situacao', (select situacao from public.solicitacao where id=v_id),
    'negociacao_ativa', p_negociacao_oferta_centavos is not null,
    'negociacao_situacao', case when p_negociacao_oferta_centavos is null
      then null else 'aguardando_profissional' end,
    'oferta_cliente_centavos', p_negociacao_oferta_centavos,
    'negociacao_expira_em', v_neg_expira,
    'desconto_indicacao_centavos', v_desconto,
    'valor_profissional_centavos', (select valor_profissional_centavos
      from public.solicitacao where id=v_id),
    'fidelidade_desconto_centavos',
      (v_preco->>'fidelidade_desconto_centavos')::bigint,
    'fidelidade_subsidio_centavos', (select fidelidade_subsidio_centavos
      from public.solicitacao where id=v_id),
    'espera_tipo', v_espera,
    'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id),
    'despacho', v_despacho, 'repetida', false);
end $$;

create or replace function public.criar_solicitacao_empresa_v11(
  p_modalidade text, p_veiculo text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_empresa_id uuid default null,
  p_espera_tipo text default null)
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
  v_espera text := coalesce(p_espera_tipo, 'entrega'); v_despacho jsonb;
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
  if v_espera not in ('entrega','presencial_banco_cartorio') then
    raise exception 'espera_tipo_invalido'; end if;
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
        'fidelidade_desconto_centavos', fidelidade_desconto_centavos,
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
    p_modalidade, p_distancia_rota_m, public.empresa_concluidos_v11(v_empresa),
    now(), coalesce(p_ida_volta,false), null, false,
    p_origem_lat, p_origem_lng, null, null);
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
    preco_referencia_centavos, valor_profissional_centavos,
    preco_sem_fidelidade_centavos, fidelidade_subsidio_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, contrato_id,
    objeto_descricao, objeto_peso_g, chave_idempotencia, ida_volta, espera_tipo)
  values ('entrega_empresarial', p_veiculo, p_modalidade,
    v_empresa, v_pessoa, p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    (v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    (v_preco->>'fidelidade_subsidio_centavos')::bigint,
    (v_preco->>'regra_tarifaria_versao')::integer,
    (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    v_forma, case when v_forma='contrato' then v_contrato.id end,
    p_objeto_descricao, p_objeto_peso_g, p_chave_idempotencia,
    coalesce(p_ida_volta,false), v_espera)
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('empresa_id', v_empresa, 'forma_pagamento', v_forma,
      'aviso', v_aviso, 'ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'espera_tipo', v_espera, 'versao_rpc', 'v11'));
  v_despacho := public.despachar_automatico_v11(v_id);
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'fidelidade_desconto_centavos',
      (v_preco->>'fidelidade_desconto_centavos')::bigint,
    'situacao', (select situacao from public.solicitacao where id=v_id),
    'empresa_id', v_empresa, 'forma_pagamento', v_forma,
    'faturamento_contrato', v_forma = 'contrato', 'aviso', v_aviso,
    'valor_profissional_centavos',
      (v_preco->>'preco_sem_fidelidade_centavos')::bigint,
    'fidelidade_subsidio_centavos',
      (v_preco->>'fidelidade_subsidio_centavos')::bigint,
    'espera_tipo', v_espera, 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id), 'despacho', v_despacho,
    'repetida', false);
end $$;

create or replace function public.definir_online_profissional(p_online boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v_desp integer := 0;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if p_online and not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado';
  end if;
  update public.perfil_profissional set online = p_online where id = v_prof;
  insert into public.presenca_profissional (profissional_id, online, atualizado_em)
    values (v_prof, p_online, now())
    on conflict (profissional_id) do update set online = excluded.online,
      atualizado_em = now();
  if p_online then
    v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  end if;
  return jsonb_build_object('perfil_profissional_id', v_prof, 'online', p_online,
    'ofertas_despachadas', v_desp);
end $$;

create or replace function public.atualizar_localizacao_profissional(
  p_lat double precision, p_lng double precision,
  p_precisao_m integer default null, p_velocidade numeric default null,
  p_rumo numeric default null, p_registrado_em timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_pres public.presenca_profissional%rowtype; v_desp integer := 0;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado'; end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90
     or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_precisao_m is not null and p_precisao_m not between 0 and 10000 then
    raise exception 'precisao_invalida'; end if;
  if p_velocidade is not null and p_velocidade < 0 then
    raise exception 'velocidade_invalida'; end if;
  if p_rumo is not null and p_rumo not between 0 and 360 then
    raise exception 'rumo_invalido'; end if;
  if p_registrado_em is not null
     and (p_registrado_em < now() - interval '5 minutes'
          or p_registrado_em > now() + interval '1 minute') then
    raise exception 'timestamp_fora_da_janela'; end if;
  select * into v_pres from public.presenca_profissional
   where profissional_id = v_prof for update;
  if not found then
    insert into public.presenca_profissional (profissional_id, online)
    values (v_prof, coalesce((select online from public.perfil_profissional
      where id = v_prof), false))
    returning * into v_pres;
  end if;
  if not (v_pres.online or v_pres.em_servico
      or coalesce((select online from public.perfil_profissional
        where id = v_prof), false)) then
    raise exception 'profissional_offline'; end if;
  update public.presenca_profissional set online = true,
    posicao = st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography,
    precisao_m = p_precisao_m, velocidade = p_velocidade, rumo = p_rumo,
    atualizado_em = now()
  where profissional_id = v_prof;
  if not v_pres.em_servico then
    v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  end if;
  return jsonb_build_object('perfil_profissional_id', v_prof,
    'lat', p_lat, 'lng', p_lng, 'precisao_m', p_precisao_m,
    'atualizado_em', now(), 'ofertas_despachadas', v_desp);
end $$;

create or replace function public.transicao_solicitacao(
  p_solicitacao_id uuid, p_acao text, p_motivo text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pessoa uuid := public.pessoa_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id(); v_nova text;
  v_espera jsonb; v_taxa bigint := 0; v_cfg jsonb; v_cart uuid;
  v_valor_prof bigint; v_indicacao jsonb; v_periodo text;
begin
  if p_acao = 'retomar' then
    return public.retomar_apos_espera(p_solicitacao_id);
  end if;
  if p_acao = 'iniciar_deslocamento' then
    return public.iniciar_deslocamento(p_solicitacao_id);
  end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;

  if p_acao = 'concluir' then
    if v_sol.profissional_id is distinct from v_prof then
      raise exception 'somente_designado'; end if;
    if v_sol.situacao = 'concluida' then
      return jsonb_build_object('situacao','concluida','repetida',true,
        'preco_final_centavos', v_sol.preco_final_centavos);
    end if;
    if v_sol.situacao not in ('aceita','a_caminho_retirada','chegou_retirada','em_andamento') then
      raise exception 'transicao_invalida'; end if;
    v_espera := public.fechar_espera_v11(p_solicitacao_id);
    select * into v_sol from public.solicitacao where id = p_solicitacao_id;
    v_nova := 'concluida';
    update public.solicitacao set situacao=v_nova, concluida_em=now(),
      atualizado_em=now(),
      pagamento_confirmado_em = coalesce(pagamento_confirmado_em,
        case when exists (select 1 from public.pix_transacao
              where solicitacao_id=p_solicitacao_id
                and tipo='cobranca_cliente' and situacao='criada_simulada')
             then null else now() end)
     where id=p_solicitacao_id;
    if v_sol.solicitante_passageiro_id is not null then
      update public.perfil_passageiro
         set pedidos_concluidos = pedidos_concluidos + 1
       where id = v_sol.solicitante_passageiro_id;
    end if;
    if v_sol.empresa_id is not null then
      update public.empresa set pedidos_concluidos_mes = pedidos_concluidos_mes + 1,
        atualizado_em = now() where id = v_sol.empresa_id;
      v_periodo := to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM');
      insert into public.fidelidade_contagem (empresa_id, periodo, concluidos_qtd)
      values (v_sol.empresa_id, v_periodo, 1)
      on conflict (empresa_id, periodo) where empresa_id is not null
      do update set concluidos_qtd = public.fidelidade_contagem.concluidos_qtd + 1,
        atualizado_em = now();
    end if;
    update public.presenca_profissional set em_servico=false,
      solicitacao_atual_id=null, atualizado_em=now()
     where profissional_id = v_prof;
    -- credito ao profissional: valor_profissional (acordado/referencia +
    -- espera; desconto de indicacao subsidiado pela plataforma)
    v_valor_prof := coalesce(v_sol.valor_profissional_centavos,
      v_sol.preco_final_centavos);
    select id into v_cart from public.carteira
     where perfil_profissional_id = v_prof;
    if v_cart is not null and v_valor_prof > 0 then
      perform public.movimentar_interno_v11(v_cart, 'credito', v_valor_prof,
        'solicitacao', p_solicitacao_id,
        'conclusao:' || p_solicitacao_id::text,
        'Conclusao VAI E VEM v11 (teste, sem dinheiro real)');
    end if;
    -- ledger: desconto de fidelidade/indicacao e so do cliente; a
    -- plataforma cobre a diferenca (profissional ja creditado no cheio)
    insert into public.subsidio_plataforma_ledger
      (solicitacao_id, tipo, valor_centavos, chave_idempotencia, descricao)
    select p_solicitacao_id, t.tipo, t.valor,
      'subsidio:' || t.tipo || ':' || p_solicitacao_id::text,
      'Plataforma cobre desconto do cliente (v12, teste)'
    from (values ('fidelidade', coalesce(v_sol.fidelidade_subsidio_centavos,0)),
                 ('indicacao', coalesce(v_sol.desconto_indicacao_centavos,0)))
         as t(tipo, valor)
    where t.valor > 0
    on conflict (chave_idempotencia) do nothing;
    v_indicacao := public.processar_indicacao_v11(p_solicitacao_id);
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, 'concluida', 'pessoa', v_pessoa,
      jsonb_build_object('espera', v_espera, 'indicacao', v_indicacao,
        'valor_profissional_centavos', v_valor_prof, 'versao_rpc','v11'));
    return jsonb_build_object('situacao', v_nova, 'repetida', false,
      'preco_final_centavos', (select preco_final_centavos
        from public.solicitacao where id=p_solicitacao_id),
      'valor_profissional_centavos', v_valor_prof,
      'espera', v_espera, 'indicacao', v_indicacao,
      'subsidio_plataforma_centavos',
        coalesce(v_sol.fidelidade_subsidio_centavos,0)
        + coalesce(v_sol.desconto_indicacao_centavos,0));
  end if;

  if p_acao = 'cancelar' then
    if v_sol.situacao in ('cancelada_solicitante','cancelada_profissional') then
      return jsonb_build_object('situacao', v_sol.situacao, 'repetida', true,
        'taxa_cancelamento_centavos', v_sol.taxa_cancelamento_centavos);
    end if;
    if v_sol.situacao in ('concluida','expirada_sem_aceite') then
      raise exception 'transicao_invalida'; end if;
    if v_sol.solicitado_por <> v_pessoa
       and v_sol.profissional_id is distinct from v_prof
       and not public.eh_admin() then raise exception 'sem_permissao'; end if;
    v_cfg := public.config_atual_v11('espera');
    if v_sol.profissional_id is not null and v_sol.profissional_id = v_prof
       and v_sol.solicitado_por <> v_pessoa then
      -- profissional cancela: sem taxa ao cliente
      v_nova := 'cancelada_profissional'; v_taxa := 0;
    elsif public.eh_admin() and v_sol.solicitado_por <> v_pessoa then
      v_nova := 'cancelada_solicitante'; v_taxa := 0;
    else
      -- cliente: gratis antes do aceite e antes do deslocamento;
      -- apos deslocamento iniciado, taxa configurada (R$ 5,00)
      v_nova := 'cancelada_solicitante';
      if v_sol.profissional_id is not null
         and (v_sol.deslocamento_iniciado_em is not null
              or v_sol.situacao in
                 ('a_caminho_retirada','chegou_retirada','em_andamento')) then
        v_taxa := coalesce(
          (v_cfg->>'taxa_cancelamento_apos_deslocamento_centavos')::bigint, 500);
      else
        v_taxa := 0;
      end if;
    end if;
    -- fecha espera aberta sem cobrar alem da taxa (espera so apos CHEGUEI;
    -- se ja retomou, espera ja foi cobrada no preco)
    if exists (select 1 from public.medicao_espera
        where solicitacao_id=p_solicitacao_id and fim_em is null) then
      update public.medicao_espera set fim_em=now(),
        segundos_medidos=greatest(0,
          floor(extract(epoch from (now()-inicio_em)))::integer),
        valor_cobrado_centavos=0, regra_versao=11
       where solicitacao_id=p_solicitacao_id and fim_em is null;
    end if;
    update public.solicitacao set situacao=v_nova, cancelada_em=now(),
      cancelamento_motivo=p_motivo, cancelado_por=v_pessoa,
      taxa_cancelamento_centavos=v_taxa, atualizado_em=now(),
      negociacao_situacao = case when negociacao_ativa
        and negociacao_situacao in ('aguardando_profissional','contraproposta_pendente')
        then 'encerrada_sem_acordo' else negociacao_situacao end
     where id=p_solicitacao_id;
    update public.oferta_despacho set resposta='substituida', respondida_em=now()
     where solicitacao_id=p_solicitacao_id and resposta='pendente';
    update public.negociacao_oferta set situacao='substituida', respondida_em=now()
     where solicitacao_id=p_solicitacao_id and situacao='pendente';
    update public.presenca_profissional set em_servico=false,
      solicitacao_atual_id=null, atualizado_em=now()
     where solicitacao_atual_id=p_solicitacao_id;
    if v_taxa > 0 then
      -- debita o cliente (carteira pode ficar negativa = valor a pagar;
      -- empresa sem carteira: taxa registrada na solicitacao/evento)
      v_cart := public.carteira_da_pessoa_v11(v_sol.solicitado_por);
      if v_cart is not null and v_sol.empresa_id is null then
        perform public.movimentar_interno_v11(v_cart, 'debito', v_taxa,
          'cancelamento', p_solicitacao_id,
          'cancelamento:cliente:' || p_solicitacao_id::text,
          'Taxa de cancelamento apos deslocamento (teste)');
      end if;
      select id into v_cart from public.carteira
       where perfil_profissional_id = v_sol.profissional_id;
      if v_cart is not null then
        perform public.movimentar_interno_v11(v_cart, 'credito', v_taxa,
          'cancelamento', p_solicitacao_id,
          'cancelamento:profissional:' || p_solicitacao_id::text,
          'Compensacao cancelamento apos deslocamento (teste)');
      end if;
    end if;
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, v_nova, 'pessoa', v_pessoa,
      jsonb_build_object('motivo', p_motivo,
        'taxa_cancelamento_centavos', v_taxa, 'versao_rpc','v11'));
    return jsonb_build_object('situacao', v_nova, 'repetida', false,
      'taxa_cancelamento_centavos', v_taxa);
  end if;
  raise exception 'acao_invalida';
end $$;

create or replace function public.acompanhamento_solicitacao(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pres public.presenca_profissional%rowtype;
  v_med public.medicao_espera%rowtype; v_eh_prof boolean;
begin
  perform public.despachar_automatico_v11(p_solicitacao_id);
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  v_eh_prof := v_sol.profissional_id is not null
    and v_sol.profissional_id = public.perfil_profissional_atual_id();
  if not (public.eh_admin()
      or v_sol.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or v_sol.empresa_id = public.empresa_atual_id()
      or v_eh_prof) then
    raise exception 'sem_permissao'; end if;
  if v_sol.profissional_id is not null then
    select * into v_pres from public.presenca_profissional
      where profissional_id = v_sol.profissional_id;
  end if;
  select * into v_med from public.medicao_espera where solicitacao_id = v_sol.id;
  return jsonb_build_object(
    'solicitacao_id', v_sol.id, 'situacao', v_sol.situacao,
    'tipo', v_sol.tipo, 'veiculo', v_sol.veiculo,
    'modalidade_empresarial', v_sol.modalidade_empresarial,
    'forma_pagamento', v_sol.forma_pagamento, 'ida_volta', v_sol.ida_volta,
    'origem_texto', v_sol.origem_texto, 'destino_texto', v_sol.destino_texto,
    'origem_lat', st_y(v_sol.origem_posicao::geometry),
    'origem_lng', st_x(v_sol.origem_posicao::geometry),
    'destino_lat', st_y(v_sol.destino_posicao::geometry),
    'destino_lng', st_x(v_sol.destino_posicao::geometry),
    'passageiro_lat', v_sol.passageiro_lat,
    'passageiro_lng', v_sol.passageiro_lng,
    'passageiro_precisao_m', v_sol.passageiro_precisao_m,
    'passageiro_posicao_em', v_sol.passageiro_posicao_em,
    'paradas', public.paradas_json_v7(v_sol.id),
    'distancia_rota_m', v_sol.distancia_rota_m,
    'preco_final_centavos', v_sol.preco_final_centavos,
    'preco_referencia_centavos', v_sol.preco_referencia_centavos,
    'valor_profissional_centavos', case when v_eh_prof or public.eh_admin()
      then v_sol.valor_profissional_centavos else null end,
    'negociacao_ativa', v_sol.negociacao_ativa,
    'negociacao_situacao', v_sol.negociacao_situacao,
    'oferta_cliente_centavos', v_sol.oferta_cliente_centavos,
    'preco_acordado_centavos', v_sol.preco_acordado_centavos,
    'negociacao_expira_em', v_sol.negociacao_expira_em,
    'contrapropostas_pendentes', (select count(*)::integer
      from public.negociacao_oferta where solicitacao_id=v_sol.id
        and autor_tipo='profissional' and situacao='pendente'
        and expira_em > now()),
    'espera_tipo', v_sol.espera_tipo,
    'espera_valor_centavos', v_sol.espera_valor_centavos,
    'espera_inicio_em', v_med.inicio_em,
    'espera_minutos_gratis', v_med.minutos_gratis,
    'espera_gratis_ate', case when v_med.inicio_em is null then null
      else v_med.inicio_em + make_interval(mins => coalesce(v_med.minutos_gratis,0)) end,
    'espera_segundos_medidos', v_med.segundos_medidos,
    'taxa_cancelamento_centavos', v_sol.taxa_cancelamento_centavos,
    'desconto_indicacao_centavos', v_sol.desconto_indicacao_centavos,
    'deslocamento_iniciado_em', v_sol.deslocamento_iniciado_em,
    'chegou_em', v_sol.chegou_em, 'concluida_em', v_sol.concluida_em,
    'profissional_nome', (select p.nome from public.perfil_profissional pr
      join public.pessoa p on p.id = pr.pessoa_id where pr.id = v_sol.profissional_id),
    'profissional_placa', coalesce(
      (select v.placa from public.veiculo v where v.id = v_sol.veiculo_id),
      (select v.placa from public.veiculo v
        where v.profissional_id = v_sol.profissional_id and v.ativo limit 1)),
    'profissional_veiculo_tipo', coalesce(
      (select v.tipo from public.veiculo v where v.id = v_sol.veiculo_id),
      v_sol.veiculo),
    'profissional_lat', case when v_pres.posicao is null then null
      else st_y(v_pres.posicao::geometry) end,
    'profissional_lng', case when v_pres.posicao is null then null
      else st_x(v_pres.posicao::geometry) end,
    'profissional_precisao_m', v_pres.precisao_m,
    'profissional_posicao_em', v_pres.atualizado_em,
    'distancia_profissional_retirada_m', case when v_pres.posicao is null then null
      else round(st_distance(v_pres.posicao, v_sol.origem_posicao))::integer end,
    'profissional_posicao_idade_s', case when v_pres.atualizado_em is null then null
      else greatest(0, floor(extract(epoch from (now()-v_pres.atualizado_em)))::integer) end,
    'parte_v12', true) || jsonb_build_object(
    'empresa_id', v_sol.empresa_id,
    'objeto_descricao', v_sol.objeto_descricao,
    'objeto_peso_g', v_sol.objeto_peso_g,
    'passageiros_qtd', v_sol.passageiros_qtd,
    'criada_em', v_sol.criada_em, 'aceita_em', v_sol.aceita_em,
    'cancelada_em', v_sol.cancelada_em,
    'fidelidade_desconto_centavos', v_sol.fidelidade_desconto_centavos,
    'preco_sem_fidelidade_centavos', v_sol.preco_sem_fidelidade_centavos,
    'fidelidade_subsidio_centavos', case when v_eh_prof or public.eh_admin()
      then v_sol.fidelidade_subsidio_centavos else null end,
    'ofertas_pendentes', (select count(*)::integer from public.oferta_despacho
      where solicitacao_id=v_sol.id and resposta='pendente' and expira_em > now()),
    'procurando_profissional', v_sol.situacao in ('criada','ofertada'),
    'pode_cancelar', v_sol.situacao in
      ('criada','ofertada','aceita','a_caminho_retirada','chegou_retirada','em_andamento'),
    'taxa_se_cancelar_agora_centavos', case
      when v_sol.profissional_id is not null and not v_eh_prof
       and (v_sol.deslocamento_iniciado_em is not null
            or v_sol.situacao in ('a_caminho_retirada','chegou_retirada','em_andamento'))
      then coalesce((public.config_atual_v11('espera')
        ->>'taxa_cancelamento_apos_deslocamento_centavos')::bigint, 500)
      else 0 end,
    'mesmo_dono_teste', v_sol.solicitado_por = public.pessoa_atual_id()
      and v_sol.profissional_id is not null
      and v_sol.profissional_id = public.perfil_profissional_atual_id(),
    'favorito_profissional', v_sol.profissional_id is not null and exists (
      select 1 from public.favorito_profissional fp
       where fp.pessoa_id = public.pessoa_atual_id()
         and fp.profissional_id = v_sol.profissional_id));
end $$;

-- ================= wrappers v12 (preco/criacao) =================
create or replace function public.prever_preco_v12(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select public.prever_preco_v10(p_tipo,p_veiculo,p_modalidade,p_distancia_m,
    p_ida_volta,p_retirada_lat,p_retirada_lng)
    || jsonb_build_object('versao_rpc','v12',
      'desconto_so_do_cliente', true,
      'profissional_recebe_valor_normal', true)
$$;

create or replace function public.criar_solicitacao_v12(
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
  p_passageiro_precisao_m integer default null,
  p_negociacao_oferta_centavos bigint default null,
  p_espera_tipo text default null)
returns jsonb language sql security definer
set search_path = public, pg_temp as $$
  select public.criar_solicitacao_v11(p_tipo,p_veiculo,p_modalidade,
    p_origem_texto,p_destino_texto,p_origem_lat,p_origem_lng,
    p_destino_lat,p_destino_lng,p_distancia_rota_m,p_chave_idempotencia,
    p_objeto_descricao,p_objeto_peso_g,p_passageiros_qtd,p_ida_volta,
    p_paradas,p_passageiro_lat,p_passageiro_lng,p_passageiro_precisao_m,
    p_negociacao_oferta_centavos,p_espera_tipo)
    || jsonb_build_object('versao_rpc','v12')
$$;

create or replace function public.criar_solicitacao_empresa_v12(
  p_modalidade text, p_veiculo text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_empresa_id uuid default null,
  p_espera_tipo text default null)
returns jsonb language sql security definer
set search_path = public, pg_temp as $$
  select public.criar_solicitacao_empresa_v11(p_modalidade,p_veiculo,
    p_origem_texto,p_destino_texto,p_origem_lat,p_origem_lng,
    p_destino_lat,p_destino_lng,p_distancia_rota_m,p_chave_idempotencia,
    p_objeto_descricao,p_objeto_peso_g,p_ida_volta,p_paradas,
    p_empresa_id,p_espera_tipo)
    || jsonb_build_object('versao_rpc','v12')
$$;

-- ================= empresa: perfil / creditos / limite =================
create or replace function public.minha_empresa_v12(p_empresa_id uuid default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  v_emp public.empresa%rowtype; v_con public.contrato_empresarial%rowtype;
  v_comprometido bigint := 0; v_concluidos integer := 0; v_fid jsonb;
  v_pct numeric := 0; i integer;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then
    return jsonb_build_object('tem_empresa', false, 'empresa', null,
      'contrato', null, 'credito', null);
  end if;
  select * into v_emp from public.empresa where id = v_empresa;
  if not found or not (public.eh_admin()
      or v_emp.responsavel_perfil_id = public.perfil_passageiro_atual_id()) then
    raise exception 'sem_permissao_empresa'; end if;
  select * into v_con from public.contrato_empresarial
   where empresa_id = v_empresa and situacao = 'ativo'
     and vigencia_inicio <= current_date
     and (vigencia_fim is null or vigencia_fim >= current_date)
   order by criado_em desc limit 1;
  if v_con.id is not null then
    select coalesce(sum(preco_final_centavos),0) into v_comprometido
      from public.solicitacao
     where contrato_id = v_con.id and forma_pagamento = 'contrato'
       and situacao not in ('cancelada_solicitante','cancelada_profissional',
                            'expirada_sem_aceite');
  end if;
  v_concluidos := public.empresa_concluidos_v11(v_empresa);
  v_fid := public.config_atual_v11('fidelidade')->'empresarial';
  if coalesce((v_fid->>'desconto_ativo')::boolean, false)
     and v_fid->'faixas_pedidos' is not null then
    for i in 0 .. least(jsonb_array_length(v_fid->'faixas_pedidos'),
                        jsonb_array_length(v_fid->'percentuais')) - 1 loop
      if v_concluidos >= (v_fid->'faixas_pedidos'->>i)::integer then
        v_pct := (v_fid->'percentuais'->>i)::numeric;
      end if;
    end loop;
    v_pct := least(v_pct, 8);
  end if;
  return jsonb_build_object(
    'tem_empresa', true,
    'empresa', jsonb_build_object(
      'empresa_id', v_emp.id, 'razao_social', v_emp.razao_social,
      'nome_fantasia', v_emp.nome_fantasia,
      'documento_empresa', v_emp.documento_empresa,
      'situacao', v_emp.situacao, 'criada_em', v_emp.criado_em),
    'contrato', case when v_con.id is null then null else jsonb_build_object(
      'contrato_id', v_con.id, 'situacao', v_con.situacao,
      'modalidades_autorizadas', to_jsonb(v_con.modalidades_autorizadas),
      'limite_credito_centavos', v_con.limite_credito_centavos,
      'dia_fechamento', v_con.dia_fechamento,
      'prazo_pagamento_dias', v_con.prazo_pagamento_dias,
      'vigencia_inicio', v_con.vigencia_inicio,
      'vigencia_fim', v_con.vigencia_fim) end,
    'credito', jsonb_build_object(
      'tem_contrato_ativo', v_con.id is not null,
      'limite_centavos', case when v_con.id is null then null
        else v_con.limite_credito_centavos end,
      'comprometido_centavos', v_comprometido,
      'disponivel_centavos', case when v_con.id is null then null
        else greatest(v_con.limite_credito_centavos - v_comprometido, 0) end,
      'sem_contrato_paga_individual', v_con.id is null),
    'fidelidade', jsonb_build_object(
      'pedidos_concluidos', v_concluidos,
      'desconto_percentual_atual', v_pct, 'teto_percentual', 8),
    'solicitacao_contrato', (select jsonb_build_object(
        'solicitacao_contrato_id', sc.id, 'situacao', sc.situacao,
        'criado_em', sc.criado_em)
      from public.solicitacao_contrato sc where sc.empresa_id = v_empresa
      order by sc.criado_em desc limit 1),
    'faturas_abertas', (select coalesce(jsonb_agg(jsonb_build_object(
        'fatura_id', f.id, 'numero', f.numero,
        'valor_centavos', f.valor_centavos, 'vencimento', f.vencimento,
        'situacao', f.situacao) order by f.vencimento), '[]'::jsonb)
      from public.fatura f
      join public.contrato_empresarial c on c.id = f.contrato_id
      where c.empresa_id = v_empresa
        and f.situacao in ('aberta','gerada','bloqueada',
                           'parcialmente_paga','atrasada')),
    'pedidos_recentes', (select coalesce(jsonb_agg(jsonb_build_object(
        'solicitacao_id', s.id, 'situacao', s.situacao,
        'modalidade_empresarial', s.modalidade_empresarial,
        'veiculo', s.veiculo, 'origem_texto', s.origem_texto,
        'destino_texto', s.destino_texto,
        'preco_final_centavos', s.preco_final_centavos,
        'forma_pagamento', s.forma_pagamento, 'criada_em', s.criada_em)
        order by s.criada_em desc), '[]'::jsonb)
      from (select * from public.solicitacao where empresa_id = v_empresa
            order by criada_em desc limit 20) s));
end $$;

create or replace function public.atualizar_minha_empresa_v12(
  p_razao_social text default null, p_nome_fantasia text default null,
  p_documento_empresa text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_empresa uuid := public.empresa_atual_id();
  v_doc text := nullif(regexp_replace(
    coalesce(p_documento_empresa,''), '\D', '', 'g'), '');
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria'; end if;
  if p_razao_social is not null
     and length(trim(p_razao_social)) = 0 then
    raise exception 'razao_social_obrigatoria'; end if;
  if v_doc is not null and not public.validar_cpf_cnpj(v_doc) then
    raise exception 'documento_empresa_invalido'; end if;
  update public.empresa set
    razao_social = coalesce(nullif(trim(coalesce(p_razao_social,'')),''),
                            razao_social),
    nome_fantasia = case when p_nome_fantasia is null then nome_fantasia
      else nullif(trim(p_nome_fantasia),'') end,
    documento_empresa = coalesce(v_doc, documento_empresa),
    atualizado_em = now()
   where id = v_empresa;
  return public.minha_empresa_v12(v_empresa);
end $$;

-- ================= favoritos =================
create or replace function public.salvar_favorito_endereco_v12(
  p_rotulo text, p_endereco_texto text,
  p_lat double precision default null, p_lng double precision default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_id uuid;
begin
  if v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if length(trim(coalesce(p_rotulo,''))) not between 1 and 60
     or length(trim(coalesce(p_endereco_texto,''))) < 3 then
    raise exception 'favorito_invalido'; end if;
  if (p_lat is null) <> (p_lng is null)
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  insert into public.favorito_endereco
    (pessoa_id, rotulo, endereco_texto, posicao)
  values (v_pessoa, trim(p_rotulo), trim(p_endereco_texto),
    case when p_lat is null then null
         else st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography end)
  on conflict (pessoa_id, lower(trim(rotulo))) do update set
    endereco_texto = excluded.endereco_texto,
    posicao = excluded.posicao, atualizado_em = now()
  returning id into v_id;
  return jsonb_build_object('favorito_id', v_id, 'rotulo', trim(p_rotulo),
    'endereco_texto', trim(p_endereco_texto), 'lat', p_lat, 'lng', p_lng);
end $$;

create or replace function public.listar_favoritos_v12()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
begin
  if v_pessoa is null then raise exception 'nao_autenticado'; end if;
  return jsonb_build_object(
    'enderecos', (select coalesce(jsonb_agg(jsonb_build_object(
        'favorito_id', id, 'rotulo', rotulo,
        'endereco_texto', endereco_texto,
        'lat', case when posicao is null then null
                    else st_y(posicao::geometry) end,
        'lng', case when posicao is null then null
                    else st_x(posicao::geometry) end,
        'criado_em', criado_em) order by lower(rotulo)), '[]'::jsonb)
      from public.favorito_endereco where pessoa_id = v_pessoa),
    'profissionais', (select coalesce(jsonb_agg(jsonb_build_object(
        'profissional_id', fp.profissional_id,
        'profissional_nome', pe.nome,
        'profissional_placa', (select v.placa from public.veiculo v
          where v.profissional_id = fp.profissional_id and v.ativo limit 1),
        'avaliacao_media', pp.avaliacao_media,
        'online', pp.online, 'favoritado_em', fp.criado_em)
        order by fp.criado_em desc), '[]'::jsonb)
      from public.favorito_profissional fp
      join public.perfil_profissional pp on pp.id = fp.profissional_id
      join public.pessoa pe on pe.id = pp.pessoa_id
      where fp.pessoa_id = v_pessoa));
end $$;

create or replace function public.remover_favorito_endereco_v12(p_favorito_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_n integer;
begin
  if v_pessoa is null then raise exception 'nao_autenticado'; end if;
  delete from public.favorito_endereco
   where id = p_favorito_id and pessoa_id = v_pessoa;
  get diagnostics v_n = row_count;
  return jsonb_build_object('removido', v_n > 0);
end $$;

create or replace function public.definir_favorito_profissional_v12(
  p_profissional_id uuid default null,
  p_solicitacao_id uuid default null,
  p_favorito boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_prof uuid := p_profissional_id;
begin
  if v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_prof is null and p_solicitacao_id is not null then
    select profissional_id into v_prof from public.solicitacao
     where id = p_solicitacao_id
       and (solicitado_por = v_pessoa or public.eh_admin());
  end if;
  if v_prof is null or not exists (select 1 from public.perfil_profissional
      where id = v_prof) then
    raise exception 'profissional_nao_encontrado'; end if;
  if coalesce(p_favorito, true) then
    insert into public.favorito_profissional (pessoa_id, profissional_id)
    values (v_pessoa, v_prof) on conflict do nothing;
  else
    delete from public.favorito_profissional
     where pessoa_id = v_pessoa and profissional_id = v_prof;
  end if;
  return jsonb_build_object('profissional_id', v_prof,
    'favorito', coalesce(p_favorito, true));
end $$;

-- ================= veiculos salvos / documentos / troca simples =================
create or replace function public.listar_veiculos_v12()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  return jsonb_build_object('veiculos', (select coalesce(jsonb_agg(
      jsonb_build_object(
        'veiculo_id', id, 'tipo', tipo, 'placa', placa, 'modelo', modelo,
        'cor', cor, 'ano', ano, 'ativo', ativo,
        'documentos_situacao', documentos_situacao,
        'documentos_validade', documentos_validade,
        'documentos_em_dia', documentos_situacao = 'aprovado'
          and (documentos_validade is null
               or documentos_validade >= current_date),
        'recebe_ofertas', documentos_situacao = 'aprovado'
          and (documentos_validade is null
               or documentos_validade >= current_date))
      order by ativo desc, criado_em), '[]'::jsonb)
    from public.veiculo where profissional_id = v_prof));
end $$;

create or replace function public.ativar_veiculo_v12(p_veiculo_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_vei public.veiculo%rowtype; v_desp integer := 0;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_vei from public.veiculo
   where id = p_veiculo_id and profissional_id = v_prof for update;
  if not found then raise exception 'veiculo_nao_encontrado'; end if;
  update public.veiculo set ativo = (id = p_veiculo_id), atualizado_em = now()
   where profissional_id = v_prof and ativo <> (id = p_veiculo_id);
  if coalesce((select online from public.perfil_profissional
                where id = v_prof), false) then
    v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  end if;
  return jsonb_build_object('veiculo_id', v_vei.id, 'tipo', v_vei.tipo,
    'placa', v_vei.placa, 'ativo', true,
    'documentos_situacao', v_vei.documentos_situacao,
    'ofertas_despachadas', v_desp);
end $$;

create or replace function public.admin_definir_documentos_veiculo_v12(
  p_veiculo_id uuid, p_situacao text, p_validade date default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11(); v_vei public.veiculo%rowtype;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_situacao not in ('pendente','aprovado','recusado','vencido') then
    raise exception 'situacao_documentos_invalida'; end if;
  update public.veiculo set documentos_situacao = p_situacao,
    documentos_validade = coalesce(p_validade, documentos_validade),
    atualizado_em = now()
   where id = p_veiculo_id returning * into v_vei;
  if not found then raise exception 'veiculo_nao_encontrado'; end if;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_depois, origem)
  values ('admin', v_admin, 'definir_documentos_veiculo', 'veiculo', v_vei.id,
    jsonb_build_object('documentos_situacao', p_situacao,
      'documentos_validade', v_vei.documentos_validade), 'funcao_servidor');
  return jsonb_build_object('veiculo_id', v_vei.id, 'tipo', v_vei.tipo,
    'placa', v_vei.placa, 'documentos_situacao', v_vei.documentos_situacao,
    'documentos_validade', v_vei.documentos_validade);
end $$;


create or replace function public.cadastrar_veiculo_v12(
  p_tipo text, p_placa text, p_modelo text default null,
  p_cor text default null, p_ano integer default null,
  p_tornar_padrao boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_r jsonb; v_id uuid;
begin
  v_r := public.cadastrar_veiculo(p_tipo,p_placa,p_modelo,p_cor,p_ano,
    p_tornar_padrao);
  v_id := (v_r->>'veiculo_id')::uuid;
  return v_r || jsonb_build_object(
    'documentos_situacao', (select documentos_situacao from public.veiculo
      where id = v_id),
    'documentos_validade', (select documentos_validade from public.veiculo
      where id = v_id),
    'recebe_ofertas', (select documentos_situacao = 'aprovado'
        and (documentos_validade is null
             or documentos_validade >= current_date)
      from public.veiculo where id = v_id),
    'aviso', case when (select documentos_situacao from public.veiculo
                          where id = v_id) = 'aprovado' then null
      else 'documentos_pendentes_de_analise_admin' end);
end $$;

-- ================= detalhe / servico atual / cancelar =================
create or replace function public.detalhe_pedido_v12(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_base jsonb := public.acompanhamento_solicitacao(p_solicitacao_id);
  v_sol public.solicitacao%rowtype;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  return v_base || jsonb_build_object(
    'versao_rpc', 'v12',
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

create or replace function public.cancelar_solicitacao_v12(
  p_solicitacao_id uuid, p_motivo text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_r jsonb;
begin
  v_r := public.transicao_solicitacao(p_solicitacao_id, 'cancelar', p_motivo);
  return v_r || jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'versao_rpc', 'v12');
end $$;

create or replace function public.meu_servico_atual_v12()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype; v_med public.medicao_espera%rowtype;
  v_espera_cfg jsonb := public.config_atual_v11('espera');
  v_cent_min integer := coalesce(
    (v_espera_cfg->>'centavos_por_minuto')::integer, 50);
  v_seg integer; v_gratis_s integer; v_exced integer;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_sol from public.solicitacao
   where profissional_id = v_prof
     and situacao in ('aceita','a_caminho_retirada','chegou_retirada',
                      'em_andamento')
   order by aceita_em desc nulls last, criada_em desc limit 1;
  if not found then
    return jsonb_build_object('tem_servico', false, 'servico', null);
  end if;
  select * into v_med from public.medicao_espera
   where solicitacao_id = v_sol.id;
  v_seg := case when v_med.inicio_em is null or v_med.fim_em is not null
    then coalesce(v_med.segundos_medidos, 0)
    else greatest(0, floor(extract(epoch
      from (now() - v_med.inicio_em)))::integer) end;
  v_gratis_s := coalesce(v_med.minutos_gratis,
    public.minutos_gratis_espera_v11(v_sol.espera_tipo)) * 60;
  v_exced := greatest(v_seg - v_gratis_s, 0);
  return jsonb_build_object('tem_servico', true, 'servico',
    public.detalhe_pedido_v12(v_sol.id) || jsonb_build_object(
      'solicitante_nome', (select pe.nome from public.pessoa pe
        where pe.id = v_sol.solicitado_por),
      'empresa_nome', (select e.razao_social from public.empresa e
        where e.id = v_sol.empresa_id),
      'valor_profissional_centavos',
        coalesce(v_sol.valor_profissional_centavos, v_sol.preco_final_centavos),
      'espera_relogio', jsonb_build_object(
        'espera_tipo', v_sol.espera_tipo,
        'inicio_em', v_med.inicio_em,
        'minutos_gratis', v_gratis_s / 60,
        'gratis_ate', case when v_med.inicio_em is null then null
          else v_med.inicio_em + make_interval(secs => v_gratis_s) end,
        'segundos_decorridos', v_seg,
        'segundos_gratis_restantes', greatest(v_gratis_s - v_seg, 0),
        'segundos_excedentes', v_exced,
        'centavos_por_minuto', v_cent_min,
        'valor_espera_agora_centavos', case
          when v_med.fim_em is not null
            then coalesce(v_med.valor_cobrado_centavos, 0)
          else round(v_exced * v_cent_min / 60.0)::bigint end,
        'regra_texto', case v_sol.espera_tipo
          when 'presencial_banco_cartorio'
            then '5 min gratis, depois R$ 0,50/min'
          else '2 min gratis, depois R$ 0,50/min' end)));
end $$;

-- ================= carteira: somente movimentacoes reais =================
create or replace function public.minha_carteira_v12(p_limite integer default 50)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id();
  v_pass uuid := public.perfil_passageiro_atual_id();
  v_lim integer := least(greatest(coalesce(p_limite,50),1),200);
  v_resumo jsonb;
begin
  if v_pessoa is null then raise exception 'nao_autenticado'; end if;
  v_resumo := case when v_prof is not null
    then public.minha_carteira_resumo() else '{}'::jsonb end;
  return jsonb_build_object(
    'versao_rpc', 'v12',
    'somente_dados_reais', true,
    'profissional', case when v_prof is null then null else v_resumo end,
    'passageiro_saldo_centavos', (select saldo_centavos from public.carteira
      where perfil_passageiro_id = v_pass),
    'movimentacoes', (select coalesce(jsonb_agg(jsonb_build_object(
        'movimentacao_id', m.id, 'carteira_tipo', c.tipo,
        'tipo', m.tipo, 'valor_centavos', m.valor_centavos,
        'origem_tipo', m.origem_tipo, 'origem_id', m.origem_id,
        'descricao', m.descricao,
        'saldo_apos_centavos', m.saldo_apos_centavos,
        'criado_em', m.criado_em) order by m.criado_em desc), '[]'::jsonb)
      from (select mf.* from public.movimentacao_financeira mf
            join public.carteira ct on ct.id = mf.carteira_id
            where ct.perfil_profissional_id = v_prof
               or ct.perfil_passageiro_id = v_pass
            order by mf.criado_em desc limit v_lim) m
      join public.carteira c on c.id = m.carteira_id),
    'resgates', case when v_prof is null then '[]'::jsonb else
      (select coalesce(jsonb_agg(jsonb_build_object(
          'resgate_id', id, 'valor_centavos', valor_centavos,
          'situacao', situacao, 'tipo_resgate', tipo_resgate,
          'criado_em', solicitado_em) order by solicitado_em desc), '[]'::jsonb)
       from public.solicitacao_resgate where profissional_id = v_prof) end,
    'subsidios_plataforma', case when v_prof is null then '[]'::jsonb else
      (select coalesce(jsonb_agg(jsonb_build_object(
          'solicitacao_id', sl.solicitacao_id, 'tipo', sl.tipo,
          'valor_centavos', sl.valor_centavos, 'criado_em', sl.criado_em)
          order by sl.criado_em desc), '[]'::jsonb)
       from public.subsidio_plataforma_ledger sl
       join public.solicitacao s on s.id = sl.solicitacao_id
       where s.profissional_id = v_prof) end);
end $$;

create or replace function public.meu_estado_v12()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb := public.meu_estado_v11();
  v_prof uuid := public.perfil_profissional_atual_id();
begin
  return v || jsonb_build_object(
    'versao_rpc', 'v12',
    'presenca', (select jsonb_build_object(
        'online', online, 'em_servico', em_servico,
        'tem_posicao', posicao is not null,
        'atualizado_em', atualizado_em,
        'idade_s', greatest(0, floor(extract(epoch
          from (now()-atualizado_em)))::integer))
      from public.presenca_profissional where profissional_id = v_prof),
    'veiculos', case when v_prof is null then '[]'::jsonb
      else public.listar_veiculos_v12()->'veiculos' end,
    'empresa', public.minha_empresa_v12(),
    'favoritos', public.listar_favoritos_v12());
end $$;

-- ================= grants =================
revoke all on function public.profissional_compativel_v12(uuid,uuid)
  from public, anon, authenticated;
do $$
declare f text;
begin
  foreach f in array array[
    'public.diagnostico_despacho_v12(uuid)',
    'public.presenca_profissional_v12(double precision,double precision,integer)',
    'public.prever_preco_v12(text,text,text,integer,boolean,double precision,double precision)',
    'public.criar_solicitacao_v12(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer,bigint,text)',
    'public.criar_solicitacao_empresa_v12(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid,text)',
    'public.minha_empresa_v12(uuid)',
    'public.atualizar_minha_empresa_v12(text,text,text)',
    'public.salvar_favorito_endereco_v12(text,text,double precision,double precision)',
    'public.listar_favoritos_v12()',
    'public.remover_favorito_endereco_v12(uuid)',
    'public.definir_favorito_profissional_v12(uuid,uuid,boolean)',
    'public.listar_veiculos_v12()',
    'public.cadastrar_veiculo_v12(text,text,text,text,integer,boolean)',
    'public.ativar_veiculo_v12(uuid)',
    'public.admin_definir_documentos_veiculo_v12(uuid,text,date)',
    'public.detalhe_pedido_v12(uuid)',
    'public.cancelar_solicitacao_v12(uuid,text)',
    'public.meu_servico_atual_v12()',
    'public.minha_carteira_v12(integer)',
    'public.meu_estado_v12()'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

commit;

