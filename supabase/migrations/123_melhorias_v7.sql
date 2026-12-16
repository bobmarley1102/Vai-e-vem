-- 123: melhorias v7 (servidor, somente teste Supabase)
-- 1) Ida e volta (entrega): R$ 1,80/km sobre ida+volta (config 'ida_volta'),
--    dinamica (teto 25%) e fidelidade PF compoem como nas demais entregas;
--    minimo da entrega preservado. REGRA A CONFIRMAR por Carlos: vale PF e
--    empresarial de tabela, moto e carro no mesmo R$/km, ate ele decidir.
-- 2) Varias paradas (ate 5 destinos) + reordenacao pelo profissional designado.
-- 3) GPS exato do passageiro na solicitacao; ofertas/acompanhamento devolvem.
-- 4) Cadastro completo contratante/contratado p/ contrato (sem profissao),
--    CPF/CNPJ e CEP validados; campos sensiveis fora do select direto do app.
-- 5) Carteira: resumo pendente/disponivel + resgate antecipado idempotente
--    (repasse semanal: dia ainda nao definido por Carlos, nao inventado).
-- 6) Entrega empresarial real: contrato ativo fatura; sem contrato/limite,
--    individual com aviso; nunca conclui sozinha (despacho admin existente).
-- Compatibilidade: NENHUMA assinatura usada pelo app v6 muda. Novas RPCs
-- tem sufixo _v7 (sem overload ambiguo no PostgREST). listar_ofertas e
-- acompanhamento mantem assinatura e so ganham campos no JSON.
-- Sem producao, sem dado real, sem custo, nenhum segredo neste arquivo.
begin;

-- ================= colunas novas =================
alter table public.solicitacao add column if not exists ida_volta boolean not null default false;
alter table public.solicitacao add column if not exists passageiro_lat double precision;
alter table public.solicitacao add column if not exists passageiro_lng double precision;
alter table public.solicitacao add column if not exists passageiro_precisao_m integer;
alter table public.solicitacao add column if not exists passageiro_posicao_em timestamptz;
do $$ begin
  if not exists (select 1 from pg_constraint where conname='solicitacao_passageiro_gps_check') then
    alter table public.solicitacao add constraint solicitacao_passageiro_gps_check check (
      (passageiro_lat is null) = (passageiro_lng is null)
      and (passageiro_lat is null or passageiro_lat between -90 and 90)
      and (passageiro_lng is null or passageiro_lng between -180 and 180)
      and (passageiro_precisao_m is null or passageiro_precisao_m between 0 and 10000));
  end if;
  if not exists (select 1 from pg_constraint where conname='solicitacao_ida_volta_entrega_check') then
    alter table public.solicitacao add constraint solicitacao_ida_volta_entrega_check
      check (not ida_volta or tipo in ('entrega_pf','entrega_empresarial'));
  end if;
end $$;

-- contratante/contratado completos (profissao NAO coletada, decisao Carlos)
alter table public.solicitacao_contrato add column if not exists contratante_nome text;
alter table public.solicitacao_contrato add column if not exists contratante_nacionalidade text;
alter table public.solicitacao_contrato add column if not exists contratante_estado_civil text;
alter table public.solicitacao_contrato add column if not exists contratante_cpf_cnpj text;
alter table public.solicitacao_contrato add column if not exists contratante_rua text;
alter table public.solicitacao_contrato add column if not exists contratante_numero text;
alter table public.solicitacao_contrato add column if not exists contratante_bairro text;
alter table public.solicitacao_contrato add column if not exists contratante_cidade text;
alter table public.solicitacao_contrato add column if not exists contratante_uf text;
alter table public.solicitacao_contrato add column if not exists contratante_cep text;
alter table public.solicitacao_contrato add column if not exists contratante_representante text;
alter table public.solicitacao_contrato add column if not exists contratado_nome text;
alter table public.solicitacao_contrato add column if not exists contratado_nacionalidade text;
alter table public.solicitacao_contrato add column if not exists contratado_estado_civil text;
alter table public.solicitacao_contrato add column if not exists contratado_cpf_cnpj text;
alter table public.solicitacao_contrato add column if not exists contratado_rua text;
alter table public.solicitacao_contrato add column if not exists contratado_numero text;
alter table public.solicitacao_contrato add column if not exists contratado_bairro text;
alter table public.solicitacao_contrato add column if not exists contratado_cidade text;
alter table public.solicitacao_contrato add column if not exists contratado_uf text;
alter table public.solicitacao_contrato add column if not exists contratado_cep text;
alter table public.solicitacao_contrato add column if not exists contratado_representante text;

-- Sensivel fora do select direto: troca grant de tabela por colunas seguras.
-- Leitura completa so pelas funcoes meu_contrato_solicitacao (dono) e
-- admin_listar_solicitacoes_contrato (admin). RLS de linhas (090) continua.
revoke select on public.solicitacao_contrato from authenticated;
grant select (id, empresa_id, necessidades, volume_estimado, situacao,
  analise_admin, solicitado_por, criado_em, decidido_em)
  on public.solicitacao_contrato to authenticated;

-- config ida e volta (nova chave; versao 1, sem administrador ainda exigido)
insert into public.configuracao_sistema (chave, versao, valor, motivo) values
('ida_volta', 1, '{"centavos_km":180,"sobre":"ida_mais_volta",
  "aplica":["entrega_pf","entrega_empresarial"],
  "observacao":"Regra a confirmar por Carlos (empresarial e carro inclusos ate decisao)."}'::jsonb,
 '123: ida e volta R$ 1,80/km sobre ida+volta (a confirmar)')
on conflict (chave, versao) do nothing;

-- ================= resgate (repasse semanal / antecipacao) =================
create table if not exists public.solicitacao_resgate (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  carteira_id uuid not null references public.carteira(id) on delete restrict,
  valor_centavos bigint not null check (valor_centavos > 0),
  situacao text not null default 'solicitada'
    check (situacao in ('solicitada','aprovada','paga','recusada','cancelada')),
  chave_idempotencia text not null,
  observacao text,
  solicitado_em timestamptz not null default now(),
  aprovado_por uuid references public.admin_usuario(id) on delete restrict,
  aprovado_em timestamptz,
  pago_em timestamptz,
  pagamento_forma text check (pagamento_forma is null or pagamento_forma in
    ('pix','transferencia','boleto','dinheiro','outro')),
  comprovante_caminho text,
  atualizado_em timestamptz not null default now(),
  unique (profissional_id, chave_idempotencia)
);
create index if not exists solicitacao_resgate_prof_idx
  on public.solicitacao_resgate (profissional_id, solicitado_em desc);
create index if not exists solicitacao_resgate_situacao_idx
  on public.solicitacao_resgate (situacao, solicitado_em);
alter table public.solicitacao_resgate enable row level security;
alter table public.solicitacao_resgate force row level security;
revoke all on public.solicitacao_resgate from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname='resgate_escrita_servidor') then
    create trigger resgate_escrita_servidor
      before insert or update or delete on public.solicitacao_resgate
      for each row execute function public.bloquear_escrita_critica_app();
  end if;
  if not exists (select 1 from pg_trigger where tgname='resgate_tocar_atualizado_em') then
    create trigger resgate_tocar_atualizado_em
      before update on public.solicitacao_resgate
      for each row execute function public.tocar_atualizado_em();
  end if;
end $$;

-- ================= validadores internos =================
create or replace function public.validar_cpf_cnpj(p_doc text)
returns boolean language plpgsql immutable security definer
set search_path = public, pg_temp as $$
declare d text := regexp_replace(coalesce(p_doc,''), '\D', '', 'g');
  s integer; i integer; r integer;
begin
  if length(d) = 11 then  -- CPF
    if d ~ '^(\d)\1{10}$' then return false; end if;
    s := 0; for i in 1..9 loop s := s + substr(d,i,1)::int * (11-i); end loop;
    r := (s * 10) % 11; if r = 10 then r := 0; end if;
    if r <> substr(d,10,1)::int then return false; end if;
    s := 0; for i in 1..10 loop s := s + substr(d,i,1)::int * (12-i); end loop;
    r := (s * 10) % 11; if r = 10 then r := 0; end if;
    return r = substr(d,11,1)::int;
  elsif length(d) = 14 then  -- CNPJ
    if d ~ '^(\d)\1{13}$' then return false; end if;
    s := 0; for i in 1..12 loop
      s := s + substr(d,i,1)::int * (case when i <= 4 then 6-i else 14-i end); end loop;
    r := s % 11; r := case when r < 2 then 0 else 11 - r end;
    if r <> substr(d,13,1)::int then return false; end if;
    s := 0; for i in 1..13 loop
      s := s + substr(d,i,1)::int * (case when i <= 5 then 7-i else 15-i end); end loop;
    r := s % 11; r := case when r < 2 then 0 else 11 - r end;
    return r = substr(d,14,1)::int;
  end if;
  return false;
end $$;

create or replace function public.validar_cep_br(p_cep text)
returns boolean language sql immutable security definer
set search_path = public, pg_temp as $$
  select regexp_replace(coalesce(p_cep,''), '\D', '', 'g') ~ '^[0-9]{8}$'
$$;

-- ================= preco v7 (nucleo interno) =================
-- p_distancia_m = distancia de IDA (origem -> ... -> destino final).
-- Ida e volta: base = centavos_km config x 2 x km_ida, minimo da entrega
-- preservado; dinamica/fidelidade compoem igual a calcular_preco_em (122).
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
    v_base := greatest(round(2 * v_km * v_iv_cent_km)::bigint, v_minimo);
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

-- previa v7: so preco final (+versoes), igual a prever_preco (122)
create or replace function public.prever_preco_v7(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id();
  v_concluidos integer := 0; v_preco jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_perfil is null and public.empresa_atual_id() is null and not public.eh_admin() then
    raise exception 'perfil_passageiro_necessario'; end if;
  if v_perfil is not null then
    select pedidos_concluidos into v_concluidos
      from public.perfil_passageiro where id = v_perfil;
  end if;
  v_preco := public.calcular_preco_v7_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_m, v_concluidos, now(), coalesce(p_ida_volta,false), null, false);
  return jsonb_build_object(
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'regra_tarifaria_versao', (v_preco->>'regra_tarifaria_versao')::integer,
    'dinamica_versao', (v_preco->>'dinamica_versao')::integer,
    'ida_volta', coalesce(p_ida_volta,false));
end $$;

-- ================= paradas (interno) =================
-- p_paradas: [{endereco_texto, lat, lng}, ...] ate 5 destinos, na ordem.
-- Vazio/null: destino unico vira parada 1 (reordenacao uniforme).
create or replace function public.registrar_paradas_v7(p_solicitacao_id uuid,
  p_paradas jsonb, p_destino_texto text,
  p_destino_lat double precision, p_destino_lng double precision)
returns integer language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_item jsonb; v_i integer := 0; v_lat double precision; v_lng double precision;
begin
  if p_paradas is null or p_paradas = '[]'::jsonb then
    insert into public.parada (solicitacao_id, ordem, endereco_texto, posicao)
    values (p_solicitacao_id, 1, p_destino_texto,
      st_setsrid(st_makepoint(p_destino_lng, p_destino_lat),4326)::geography);
    return 1;
  end if;
  if jsonb_typeof(p_paradas) <> 'array' then raise exception 'paradas_formato_invalido'; end if;
  if jsonb_array_length(p_paradas) > 5 then raise exception 'maximo_5_destinos'; end if;
  for v_item in select * from jsonb_array_elements(p_paradas) loop
    v_i := v_i + 1;
    v_lat := (v_item->>'lat')::double precision;
    v_lng := (v_item->>'lng')::double precision;
    if length(trim(coalesce(v_item->>'endereco_texto',''))) = 0
       or v_lat is null or v_lng is null
       or v_lat not between -90 and 90 or v_lng not between -180 and 180 then
      raise exception 'parada_invalida_%', v_i; end if;
    insert into public.parada (solicitacao_id, ordem, endereco_texto, posicao)
    values (p_solicitacao_id, v_i, trim(v_item->>'endereco_texto'),
      st_setsrid(st_makepoint(v_lng, v_lat),4326)::geography);
  end loop;
  return v_i;
end $$;

create or replace function public.paradas_json_v7(p_solicitacao_id uuid)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'parada_id', id, 'ordem', ordem, 'endereco_texto', endereco_texto,
      'lat', st_y(posicao::geometry), 'lng', st_x(posicao::geometry),
      'situacao', situacao) order by ordem), '[]'::jsonb)
  from public.parada where solicitacao_id = p_solicitacao_id
$$;

-- ================= criar solicitacao v7 (PF/corrida) =================
create or replace function public.criar_solicitacao_v7(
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
  v_preco := public.calcular_preco_v7_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_rota_m, v_concluidos, now(), coalesce(p_ida_volta,false), null, false);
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
      'paradas_qtd', v_qtd, 'versao_rpc', 'v7'));
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'situacao', 'criada', 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id));
end $$;

-- reordenar paradas: so profissional designado, apos aceite, preco intacto
create or replace function public.reordenar_paradas(
  p_solicitacao_id uuid, p_nova_ordem uuid[])
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype; v_pendentes uuid[]; v_slots integer[];
  v_antes jsonb; v_i integer;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.profissional_id is distinct from v_prof then
    raise exception 'somente_designado'; end if;
  if v_sol.situacao not in ('aceita','a_caminho_retirada','chegou_retirada','em_andamento') then
    raise exception 'reordenar_somente_apos_aceite'; end if;
  select array_agg(id order by ordem), array_agg(ordem order by ordem)
    into v_pendentes, v_slots
    from public.parada
    where solicitacao_id = p_solicitacao_id and situacao = 'pendente';
  if v_pendentes is null or p_nova_ordem is null
     or array_length(p_nova_ordem,1) is distinct from array_length(v_pendentes,1)
     or exists (select 1 from unnest(p_nova_ordem) x where x <> all (v_pendentes))
     or (select count(distinct x) from unnest(p_nova_ordem) x)
        <> array_length(p_nova_ordem,1) then
    raise exception 'nova_ordem_deve_ser_permutacao_das_pendentes'; end if;
  v_antes := public.paradas_json_v7(p_solicitacao_id);
  -- duas fases p/ nao colidir com unique(solicitacao_id, ordem)
  update public.parada set ordem = ordem + 1000
    where solicitacao_id = p_solicitacao_id and situacao = 'pendente';
  for v_i in 1..array_length(p_nova_ordem,1) loop
    update public.parada set ordem = v_slots[v_i] where id = p_nova_ordem[v_i];
  end loop;
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (p_solicitacao_id, 'paradas_reordenadas', 'pessoa',
    public.pessoa_atual_id(),
    jsonb_build_object('antes', v_antes,
      'depois', public.paradas_json_v7(p_solicitacao_id),
      'preco_final_centavos', v_sol.preco_final_centavos));
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'preco_final_centavos', v_sol.preco_final_centavos,
    'paradas', public.paradas_json_v7(p_solicitacao_id));
end $$;

-- ================= ofertas / acompanhamento (campos novos) =================
create or replace function public.listar_ofertas_profissional()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v jsonb;
  v_pos geography;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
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
      'ida_volta', s.ida_volta,
      'paradas', public.paradas_json_v7(s.id),
      'objeto_descricao', s.objeto_descricao, 'objeto_peso_g', s.objeto_peso_g,
      'distancia_rota_m', s.distancia_rota_m,
      'distancia_retirada_m', o.distancia_retirada_m,
      'distancia_profissional_retirada_m', case when v_pos is null then null
        else round(st_distance(v_pos, s.origem_posicao))::integer end,
      'preco_final_centavos', s.preco_final_centavos,
      'expira_em', o.expira_em) order by o.ofertada_em), '[]'::jsonb)
    into v
  from public.oferta_despacho o
  join public.solicitacao s on s.id = o.solicitacao_id
  where o.profissional_id = v_prof and o.resposta = 'pendente'
    and o.expira_em > now() and s.situacao in ('criada','ofertada');
  return jsonb_build_object('ofertas', v);
end $$;

create or replace function public.acompanhamento_solicitacao(p_solicitacao_id uuid)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pres public.presenca_profissional%rowtype;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if not (public.eh_admin()
      or v_sol.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or v_sol.empresa_id = public.empresa_atual_id()
      or v_sol.profissional_id = public.perfil_profissional_atual_id()) then
    raise exception 'sem_permissao'; end if;
  if v_sol.profissional_id is not null then
    select * into v_pres from public.presenca_profissional
      where profissional_id = v_sol.profissional_id;
  end if;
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
    'chegou_em', v_sol.chegou_em, 'concluida_em', v_sol.concluida_em,
    'profissional_nome', (select p.nome from public.perfil_profissional pr
      join public.pessoa p on p.id = pr.pessoa_id where pr.id = v_sol.profissional_id),
    'profissional_placa', (select v.placa from public.veiculo v
      where v.profissional_id = v_sol.profissional_id and v.ativo limit 1),
    'profissional_lat', case when v_pres.posicao is null then null
      else st_y(v_pres.posicao::geometry) end,
    'profissional_lng', case when v_pres.posicao is null then null
      else st_x(v_pres.posicao::geometry) end,
    'profissional_precisao_m', v_pres.precisao_m,
    'profissional_posicao_em', v_pres.atualizado_em,
    'distancia_profissional_retirada_m', case when v_pres.posicao is null then null
      else round(st_distance(v_pres.posicao, v_sol.origem_posicao))::integer end,
    'espera_segundos_medidos', (select segundos_medidos from public.medicao_espera
      where solicitacao_id = v_sol.id));
end $$;

-- ================= empresa + contrato =================
create or replace function public.criar_empresa_teste(
  p_razao_social text, p_nome_fantasia text default null,
  p_documento_empresa text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id(); v_id uuid;
  v_doc text := nullif(regexp_replace(coalesce(p_documento_empresa,''),'\D','','g'),'');
begin
  if auth.uid() is null or v_perfil is null then
    raise exception 'perfil_passageiro_necessario'; end if;
  if length(trim(coalesce(p_razao_social,''))) = 0 then
    raise exception 'razao_social_obrigatoria'; end if;
  if v_doc is not null and not public.validar_cpf_cnpj(v_doc) then
    raise exception 'documento_empresa_invalido'; end if;
  select id into v_id from public.empresa where responsavel_perfil_id = v_perfil;
  if v_id is not null then
    return jsonb_build_object('empresa_id', v_id, 'repetida', true); end if;
  insert into public.empresa (razao_social, nome_fantasia, documento_empresa,
    responsavel_perfil_id)
  values (trim(p_razao_social), nullif(trim(coalesce(p_nome_fantasia,'')),''),
    v_doc, v_perfil)
  returning id into v_id;
  return jsonb_build_object('empresa_id', v_id, 'repetida', false);
end $$;

-- valida um bloco contratante/contratado; devolve jsonb normalizado
create or replace function public.validar_parte_contrato_v7(p_parte jsonb, p_rotulo text)
returns jsonb language plpgsql immutable security definer
set search_path = public, pg_temp as $$
declare v_doc text := regexp_replace(coalesce(p_parte->>'cpf_cnpj',''),'\D','','g');
  v_cep text := regexp_replace(coalesce(p_parte->>'cep',''),'\D','','g');
  v_uf text := upper(trim(coalesce(p_parte->>'uf','')));
begin
  if p_parte is null or jsonb_typeof(p_parte) <> 'object' then
    raise exception '%_obrigatorio', p_rotulo; end if;
  if length(trim(coalesce(p_parte->>'nome',''))) = 0 then
    raise exception '%_nome_obrigatorio', p_rotulo; end if;
  if not public.validar_cpf_cnpj(v_doc) then
    raise exception '%_cpf_cnpj_invalido', p_rotulo; end if;
  if length(v_doc) = 11 then  -- pessoa fisica
    if length(trim(coalesce(p_parte->>'nacionalidade',''))) = 0 then
      raise exception '%_nacionalidade_obrigatoria', p_rotulo; end if;
    if length(trim(coalesce(p_parte->>'estado_civil',''))) = 0 then
      raise exception '%_estado_civil_obrigatorio', p_rotulo; end if;
  else  -- pessoa juridica
    if length(trim(coalesce(p_parte->>'representante',''))) = 0 then
      raise exception '%_representante_obrigatorio', p_rotulo; end if;
  end if;
  if length(trim(coalesce(p_parte->>'rua',''))) = 0
     or length(trim(coalesce(p_parte->>'numero',''))) = 0
     or length(trim(coalesce(p_parte->>'bairro',''))) = 0
     or length(trim(coalesce(p_parte->>'cidade',''))) = 0 then
    raise exception '%_endereco_incompleto', p_rotulo; end if;
  if v_uf !~ '^[A-Z]{2}$' then raise exception '%_uf_invalida', p_rotulo; end if;
  if not public.validar_cep_br(v_cep) then
    raise exception '%_cep_invalido', p_rotulo; end if;
  return jsonb_build_object(
    'nome', trim(p_parte->>'nome'),
    'nacionalidade', nullif(trim(coalesce(p_parte->>'nacionalidade','')),''),
    'estado_civil', nullif(trim(coalesce(p_parte->>'estado_civil','')),''),
    'cpf_cnpj', v_doc, 'rua', trim(p_parte->>'rua'),
    'numero', trim(p_parte->>'numero'), 'bairro', trim(p_parte->>'bairro'),
    'cidade', trim(p_parte->>'cidade'), 'uf', v_uf, 'cep', v_cep,
    'representante', nullif(trim(coalesce(p_parte->>'representante','')),''));
end $$;

create or replace function public.registrar_solicitacao_contrato_v7(
  p_contratante jsonb, p_contratado jsonb,
  p_necessidades text default null, p_volume_estimado text default null,
  p_empresa_id uuid default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  a jsonb; b jsonb; v_id uuid;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria_criar_empresa_teste'; end if;
  if not public.eh_admin() and not exists (
      select 1 from public.empresa e where e.id = v_empresa
        and e.responsavel_perfil_id = public.perfil_passageiro_atual_id()) then
    raise exception 'sem_permissao_empresa'; end if;
  a := public.validar_parte_contrato_v7(p_contratante, 'contratante');
  b := public.validar_parte_contrato_v7(p_contratado, 'contratado');
  insert into public.solicitacao_contrato (empresa_id, necessidades,
    volume_estimado, solicitado_por,
    contratante_nome, contratante_nacionalidade, contratante_estado_civil,
    contratante_cpf_cnpj, contratante_rua, contratante_numero,
    contratante_bairro, contratante_cidade, contratante_uf, contratante_cep,
    contratante_representante,
    contratado_nome, contratado_nacionalidade, contratado_estado_civil,
    contratado_cpf_cnpj, contratado_rua, contratado_numero,
    contratado_bairro, contratado_cidade, contratado_uf, contratado_cep,
    contratado_representante)
  values (v_empresa, p_necessidades, p_volume_estimado, v_pessoa,
    a->>'nome', a->>'nacionalidade', a->>'estado_civil', a->>'cpf_cnpj',
    a->>'rua', a->>'numero', a->>'bairro', a->>'cidade', a->>'uf', a->>'cep',
    a->>'representante',
    b->>'nome', b->>'nacionalidade', b->>'estado_civil', b->>'cpf_cnpj',
    b->>'rua', b->>'numero', b->>'bairro', b->>'cidade', b->>'uf', b->>'cep',
    b->>'representante')
  returning id into v_id;
  return jsonb_build_object('solicitacao_contrato_id', v_id,
    'empresa_id', v_empresa, 'situacao', 'solicitado');
end $$;

create or replace function public.contrato_solicitacao_json_v7(
  s public.solicitacao_contrato)
returns jsonb language sql immutable security definer
set search_path = public, pg_temp as $$
  select jsonb_build_object('solicitacao_contrato_id', s.id,
    'empresa_id', s.empresa_id, 'situacao', s.situacao,
    'necessidades', s.necessidades, 'volume_estimado', s.volume_estimado,
    'criado_em', s.criado_em,
    'contratante', jsonb_build_object('nome', s.contratante_nome,
      'nacionalidade', s.contratante_nacionalidade,
      'estado_civil', s.contratante_estado_civil,
      'cpf_cnpj', s.contratante_cpf_cnpj, 'rua', s.contratante_rua,
      'numero', s.contratante_numero, 'bairro', s.contratante_bairro,
      'cidade', s.contratante_cidade, 'uf', s.contratante_uf,
      'cep', s.contratante_cep, 'representante', s.contratante_representante),
    'contratado', jsonb_build_object('nome', s.contratado_nome,
      'nacionalidade', s.contratado_nacionalidade,
      'estado_civil', s.contratado_estado_civil,
      'cpf_cnpj', s.contratado_cpf_cnpj, 'rua', s.contratado_rua,
      'numero', s.contratado_numero, 'bairro', s.contratado_bairro,
      'cidade', s.contratado_cidade, 'uf', s.contratado_uf,
      'cep', s.contratado_cep, 'representante', s.contratado_representante))
$$;

create or replace function public.meu_contrato_solicitacao(
  p_solicitacao_contrato_id uuid default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare s public.solicitacao_contrato%rowtype;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into s from public.solicitacao_contrato
   where (p_solicitacao_contrato_id is null or id = p_solicitacao_contrato_id)
     and (public.eh_admin() or empresa_id = public.empresa_atual_id())
   order by criado_em desc limit 1;
  if not found then raise exception 'solicitacao_contrato_nao_encontrada'; end if;
  return public.contrato_solicitacao_json_v7(s);
end $$;

create or replace function public.admin_listar_solicitacoes_contrato()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select coalesce(jsonb_agg(public.contrato_solicitacao_json_v7(s)
      order by s.criado_em desc), '[]'::jsonb) into v
    from public.solicitacao_contrato s;
  return jsonb_build_object('solicitacoes_contrato', v);
end $$;

-- entrega empresarial: contrato ativo fatura; senao individual + aviso
create or replace function public.criar_solicitacao_empresa_v7(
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
  v_preco := public.calcular_preco_v7_em('entrega_empresarial', p_veiculo,
    p_modalidade, p_distancia_rota_m, 0, now(),
    coalesce(p_ida_volta,false), null, false);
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
      'paradas_qtd', v_qtd, 'versao_rpc', 'v7'));
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'situacao', 'criada', 'empresa_id', v_empresa,
    'forma_pagamento', v_forma,
    'faturamento_contrato', v_forma = 'contrato',
    'aviso', v_aviso, 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id));
end $$;

-- ================= carteira / resgate =================
-- movimentacao_financeira nao tem estado pendente: credito de conclusao
-- entra direto no saldo. Pendente aqui = resgates solicitados/aprovados
-- ainda nao pagos (reservados); disponivel = saldo - reservado.
create or replace function public.minha_carteira_resumo()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_cart public.carteira%rowtype; v_reservado bigint; v_cred bigint; v_deb bigint;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_cart from public.carteira where perfil_profissional_id = v_prof;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  select coalesce(sum(valor_centavos),0) into v_reservado
    from public.solicitacao_resgate
   where profissional_id = v_prof and situacao in ('solicitada','aprovada');
  select coalesce(sum(valor_centavos) filter (where tipo in ('credito','estorno')),0),
         coalesce(sum(valor_centavos) filter (where tipo='debito'),0)
    into v_cred, v_deb
    from public.movimentacao_financeira where carteira_id = v_cart.id;
  return jsonb_build_object('carteira_id', v_cart.id,
    'saldo_centavos', v_cart.saldo_centavos,
    'pendente_resgate_centavos', v_reservado,
    'disponivel_centavos', greatest(v_cart.saldo_centavos - v_reservado, 0),
    'total_creditos_centavos', v_cred, 'total_debitos_centavos', v_deb,
    'repasse_semanal_dia', null,
    'repasse_semanal_observacao',
      'dia do repasse semanal a definir por Carlos; resgate antecipado disponivel');
end $$;

create or replace function public.solicitar_resgate(
  p_valor_centavos bigint, p_chave_idempotencia text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_cart public.carteira%rowtype; v_exist public.solicitacao_resgate%rowtype;
  v_reservado bigint; v_id uuid;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  if p_valor_centavos is null or p_valor_centavos <= 0 then
    raise exception 'valor_positivo_obrigatorio'; end if;
  if length(trim(coalesce(p_chave_idempotencia,''))) = 0 then
    raise exception 'chave_idempotencia_obrigatoria'; end if;
  select * into v_exist from public.solicitacao_resgate
   where profissional_id = v_prof and chave_idempotencia = p_chave_idempotencia;
  if found then
    if v_exist.valor_centavos <> p_valor_centavos then
      raise exception 'idempotencia_conteudo_diferente'; end if;
    return jsonb_build_object('resgate_id', v_exist.id,
      'valor_centavos', v_exist.valor_centavos, 'situacao', v_exist.situacao,
      'repetida', true);
  end if;
  select * into v_cart from public.carteira
   where perfil_profissional_id = v_prof for update;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  select coalesce(sum(valor_centavos),0) into v_reservado
    from public.solicitacao_resgate
   where profissional_id = v_prof and situacao in ('solicitada','aprovada');
  if p_valor_centavos > v_cart.saldo_centavos - v_reservado then
    raise exception 'saldo_disponivel_insuficiente'; end if;
  insert into public.solicitacao_resgate
    (profissional_id, carteira_id, valor_centavos, chave_idempotencia)
  values (v_prof, v_cart.id, p_valor_centavos, p_chave_idempotencia)
  returning id into v_id;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_depois, origem)
  values ('sistema', public.pessoa_atual_id(), 'solicitar_resgate',
    'solicitacao_resgate', v_id,
    jsonb_build_object('valor_centavos', p_valor_centavos,
      'profissional_id', v_prof), 'funcao_servidor');
  return jsonb_build_object('resgate_id', v_id,
    'valor_centavos', p_valor_centavos, 'situacao', 'solicitada',
    'repetida', false);
end $$;

create or replace function public.listar_meus_resgates()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v jsonb;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('resgate_id', id,
      'valor_centavos', valor_centavos, 'situacao', situacao,
      'solicitado_em', solicitado_em, 'pago_em', pago_em,
      'pagamento_forma', pagamento_forma) order by solicitado_em desc),
    '[]'::jsonb) into v
    from public.solicitacao_resgate where profissional_id = v_prof;
  return jsonb_build_object('resgates', v);
end $$;

create or replace function public.admin_listar_resgates(p_situacao text default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('resgate_id', r.id,
      'profissional_id', r.profissional_id,
      'profissional_nome', (select p.nome from public.perfil_profissional pr
        join public.pessoa p on p.id = pr.pessoa_id where pr.id = r.profissional_id),
      'valor_centavos', r.valor_centavos, 'situacao', r.situacao,
      'solicitado_em', r.solicitado_em, 'pago_em', r.pago_em)
      order by r.solicitado_em desc), '[]'::jsonb) into v
    from public.solicitacao_resgate r
   where p_situacao is null or r.situacao = p_situacao;
  return jsonb_build_object('resgates', v);
end $$;

create or replace function public.aprovar_resgate(p_resgate_id uuid,
  p_aprovar boolean default true, p_observacao text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid; v_r public.solicitacao_resgate%rowtype; v_nova text;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select id into v_admin from public.admin_usuario
   where auth_user_id = auth.uid() and papel='administrador' and ativo;
  select * into v_r from public.solicitacao_resgate
   where id = p_resgate_id for update;
  if not found then raise exception 'resgate_nao_encontrado'; end if;
  v_nova := case when coalesce(p_aprovar,true) then 'aprovada' else 'recusada' end;
  if v_r.situacao = v_nova then
    return jsonb_build_object('resgate_id', v_r.id, 'situacao', v_nova,
      'repetida', true); end if;
  if v_r.situacao <> 'solicitada' then raise exception 'transicao_invalida'; end if;
  update public.solicitacao_resgate
     set situacao = v_nova, aprovado_por = v_admin, aprovado_em = now(),
         observacao = coalesce(p_observacao, observacao)
   where id = p_resgate_id;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_antes, resumo_depois, origem)
  values ('admin', v_admin,
    case when v_nova='aprovada' then 'aprovar_resgate' else 'recusar_resgate' end,
    'solicitacao_resgate', p_resgate_id,
    jsonb_build_object('situacao', v_r.situacao),
    jsonb_build_object('situacao', v_nova,
      'valor_centavos', v_r.valor_centavos), 'funcao_servidor');
  return jsonb_build_object('resgate_id', p_resgate_id, 'situacao', v_nova,
    'repetida', false);
end $$;

-- pagar: debita a carteira uma vez (idempotente), sem dinheiro real aqui
create or replace function public.pagar_resgate(p_resgate_id uuid,
  p_forma text default 'pix', p_comprovante_caminho text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid; v_r public.solicitacao_resgate%rowtype;
  v_cart public.carteira%rowtype; v_saldo bigint; v_mov uuid;
  v_chave text := 'resgate:' || p_resgate_id::text;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if coalesce(p_forma,'pix') not in ('pix','transferencia','boleto','dinheiro','outro') then
    raise exception 'forma_pagamento_invalida'; end if;
  select id into v_admin from public.admin_usuario
   where auth_user_id = auth.uid() and papel='administrador' and ativo;
  select * into v_r from public.solicitacao_resgate
   where id = p_resgate_id for update;
  if not found then raise exception 'resgate_nao_encontrado'; end if;
  if v_r.situacao = 'paga' then
    return jsonb_build_object('resgate_id', v_r.id, 'situacao', 'paga',
      'pago_em', v_r.pago_em, 'repetida', true); end if;
  if v_r.situacao <> 'aprovada' then
    raise exception 'resgate_precisa_estar_aprovado'; end if;
  select * into v_cart from public.carteira where id = v_r.carteira_id for update;
  if v_cart.saldo_centavos < v_r.valor_centavos then
    raise exception 'saldo_insuficiente_para_pagar_resgate'; end if;
  v_saldo := v_cart.saldo_centavos - v_r.valor_centavos;
  insert into public.movimentacao_financeira (carteira_id, tipo,
    valor_centavos, origem_tipo, origem_id, chave_idempotencia,
    saldo_apos_centavos, descricao, criado_por)
  values (v_cart.id, 'debito', v_r.valor_centavos, 'pagamento', p_resgate_id,
    v_chave, v_saldo, 'Resgate antecipado/repasse (teste, sem dinheiro real)',
    'admin:' || auth.uid()::text)
  on conflict (chave_idempotencia) do nothing
  returning id into v_mov;
  if v_mov is not null then
    update public.carteira set saldo_centavos = v_saldo, atualizado_em = now()
     where id = v_cart.id;
  end if;
  update public.solicitacao_resgate
     set situacao = 'paga', pago_em = now(),
         pagamento_forma = coalesce(p_forma,'pix'),
         comprovante_caminho = p_comprovante_caminho
   where id = p_resgate_id;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_antes, resumo_depois, origem)
  values ('admin', v_admin, 'pagar_resgate', 'solicitacao_resgate',
    p_resgate_id, jsonb_build_object('situacao', 'aprovada'),
    jsonb_build_object('situacao', 'paga',
      'valor_centavos', v_r.valor_centavos, 'saldo_apos_centavos', v_saldo),
    'funcao_servidor');
  return jsonb_build_object('resgate_id', p_resgate_id, 'situacao', 'paga',
    'valor_centavos', v_r.valor_centavos, 'saldo_apos_centavos', v_saldo,
    'repetida', false);
end $$;

-- ================= permissoes =================
revoke all on function public.validar_cpf_cnpj(text) from public, anon, authenticated;
revoke all on function public.validar_cep_br(text) from public, anon, authenticated;
revoke all on function public.calcular_preco_v7_em(text,text,text,integer,integer,timestamptz,boolean,boolean,boolean) from public, anon, authenticated;
revoke all on function public.registrar_paradas_v7(uuid,jsonb,text,double precision,double precision) from public, anon, authenticated;
revoke all on function public.paradas_json_v7(uuid) from public, anon, authenticated;
revoke all on function public.validar_parte_contrato_v7(jsonb,text) from public, anon, authenticated;
revoke all on function public.contrato_solicitacao_json_v7(public.solicitacao_contrato) from public, anon, authenticated;

revoke all on function public.prever_preco_v7(text,text,text,integer,boolean) from public, anon;
revoke all on function public.criar_solicitacao_v7(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer) from public, anon;
revoke all on function public.reordenar_paradas(uuid,uuid[]) from public, anon;
revoke all on function public.criar_empresa_teste(text,text,text) from public, anon;
revoke all on function public.registrar_solicitacao_contrato_v7(jsonb,jsonb,text,text,uuid) from public, anon;
revoke all on function public.meu_contrato_solicitacao(uuid) from public, anon;
revoke all on function public.admin_listar_solicitacoes_contrato() from public, anon;
revoke all on function public.criar_solicitacao_empresa_v7(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid) from public, anon;
revoke all on function public.minha_carteira_resumo() from public, anon;
revoke all on function public.solicitar_resgate(bigint,text) from public, anon;
revoke all on function public.listar_meus_resgates() from public, anon;
revoke all on function public.admin_listar_resgates(text) from public, anon;
revoke all on function public.aprovar_resgate(uuid,boolean,text) from public, anon;
revoke all on function public.pagar_resgate(uuid,text,text) from public, anon;

grant execute on function public.prever_preco_v7(text,text,text,integer,boolean) to authenticated;
grant execute on function public.criar_solicitacao_v7(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer) to authenticated;
grant execute on function public.reordenar_paradas(uuid,uuid[]) to authenticated;
grant execute on function public.criar_empresa_teste(text,text,text) to authenticated;
grant execute on function public.registrar_solicitacao_contrato_v7(jsonb,jsonb,text,text,uuid) to authenticated;
grant execute on function public.meu_contrato_solicitacao(uuid) to authenticated;
grant execute on function public.admin_listar_solicitacoes_contrato() to authenticated;
grant execute on function public.criar_solicitacao_empresa_v7(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid) to authenticated;
grant execute on function public.minha_carteira_resumo() to authenticated;
grant execute on function public.solicitar_resgate(bigint,text) to authenticated;
grant execute on function public.listar_meus_resgates() to authenticated;
grant execute on function public.admin_listar_resgates(text) to authenticated;
grant execute on function public.aprovar_resgate(uuid,boolean,text) to authenticated;
grant execute on function public.pagar_resgate(uuid,text,text) to authenticated;
-- listar_ofertas_profissional/acompanhamento: grants de 119 preservados
-- (create or replace mantem ACL); reaplicar por seguranca:
revoke all on function public.listar_ofertas_profissional() from public, anon;
revoke all on function public.acompanhamento_solicitacao(uuid) from public, anon;
grant execute on function public.listar_ofertas_profissional() to authenticated;
grant execute on function public.acompanhamento_solicitacao(uuid) to authenticated;

commit;
